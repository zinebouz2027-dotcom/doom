;;; my-autocommit.el --- Commit git asynchrone à chaque sauvegarde -*- lexical-binding: t; -*-

;;; Commentary:
;; À chaque sauvegarde d'un fichier appartenant à un dépôt git, ce dépôt est
;; commité localement : tous ses changements sont ajoutés, quel que soit le
;; type de fichier. Le message est court (voir `my/autocommit-style') ; le diff
;; complet reste dans git (`git show'). Pour limiter aux dossiers choisis,
;; renseigner `my/autocommit-roots'.
;;
;; ASYNCHRONE : la sauvegarde rend la main tout de suite ; les commandes git
;; tournent en arrière-plan (processus enchaînés : add → status → diff →
;; commit). Un seul commit à la fois par dépôt : si l'on sauvegarde pendant
;; qu'un commit tourne, un nouveau cycle est relancé à la fin, une seule fois,
;; et il embarque toutes les sauvegardes intermédiaires. En quittant Emacs,
;; les commits en cours ont quelques secondes pour se terminer.
;;
;; Aucun push n'est effectué. Pour désactiver : (remove-hook 'after-save-hook
;; #'my/autocommit-after-save).
;;
;; Traces : uniquement en mode debug, c'est-à-dire avec `emacs --debug-init'
;; ou si `my/autocommit-debug' vaut t. En mode normal, le hook est silencieux,
;; sauf si git échoue : un avertissement s'affiche (tampon *Warnings*), une seule
;; fois par dépôt jusqu'au prochain cycle réussi.

;;; Code:

(require 'cl-lib)
(require 'subr-x)
(require 'seq)

(defvar my/autocommit-roots nil
  "Dossiers limitant les commits automatiques.
Si nil, tout fichier sauvegardé dans un dépôt git est commité, quel que soit
son type. Si c'est une liste de dossiers, seuls les fichiers situés sous l'un
d'eux sont commités.")

(defvar my/autocommit-debug nil
  "Si non nil, le hook écrit ses traces dans *Messages*.
Les traces sont aussi activées par `emacs --debug-init'.")

(defvar my/autocommit-delai-sortie 5
  "Secondes accordées aux commits en cours quand on quitte Emacs.")

(defun my/autocommit--debug-p ()
  "Non nil si le mode debug est actif."
  (or my/autocommit-debug
      (and (boundp 'init-file-debug) init-file-debug)))

(defvar my/autocommit-log-file
  (expand-file-name "my-autocommit.log" (or (getenv "XDG_CACHE_HOME") "~/.cache"))
  "Fichier où sont écrites les traces en mode debug.
Écrit dans un fichier, pour garder une trace durable hors de *Messages*.")

(defun my/autocommit--trace (fmt &rest args)
  "Trace formatée avec FMT et ARGS, uniquement en mode debug.
Écrite dans `my/autocommit-log-file' et affichée dans l'écho."
  (when (my/autocommit--debug-p)
    (let ((ligne (concat (format-time-string "%F %T") " [autocommit] "
                         (apply #'format fmt args) "\n")))
      (make-directory (file-name-directory my/autocommit-log-file) t)
      (write-region ligne nil my/autocommit-log-file 'append 'silent)
      (message "%s" (string-trim-right ligne)))))

;;;; Échecs visibles

(defvar my/autocommit--en-echec (make-hash-table :test #'equal)
  "Dépôts dont l'échec est déjà signalé ; retirés au premier cycle réussi.")

(defun my/autocommit--echec (root etape sortie)
  "Signale que git ETAPE a échoué dans ROOT, avec le message SORTIE de git.
Un seul avertissement par dépôt, jusqu'au prochain cycle réussi."
  (my/autocommit--trace "git %s a échoué : %s" etape (string-trim sortie))
  (unless (gethash root my/autocommit--en-echec)
    (puthash root t my/autocommit--en-echec)
    (display-warning
     'my-autocommit
     (format (concat "Commit automatique en échec dans %s (git %s) :\n%s\n"
                     "Le fichier est enregistré, mais pas commité. "
                     "La prochaine sauvegarde réessaiera.")
             root etape (string-trim sortie))
     :warning)))

(defun my/autocommit--reussite (root)
  "Cycle réussi pour ROOT : un nouvel échec sera de nouveau signalé."
  (remhash root my/autocommit--en-echec))

;;;; Racine du dépôt

(defun my/autocommit--racine (file)
  "Racine du dépôt git auquel appartient FILE, si FILE est sous `my/autocommit-roots'.
C'est le dépôt git le plus proche de FILE, quel qu'il soit."
  (if (and my/autocommit-roots
           (not (cl-some (lambda (dir) (file-in-directory-p file dir))
                         my/autocommit-roots)))
      (progn
        (my/autocommit--trace "ignoré, hors de my/autocommit-roots : %s" file)
        nil)
    (let ((dir (locate-dominating-file (file-name-directory file) ".git")))
      (if dir
          (expand-file-name dir)
        (my/autocommit--trace "aucun dépôt git pour %s" file)
        nil))))

;;;; git asynchrone

(defun my/autocommit--git-async (root args suite)
  "Lance git ARGS dans ROOT en arrière-plan, puis appelle (SUITE CODE SORTIE)."
  (let ((tampon (generate-new-buffer " *autocommit-git*")))
   (condition-case err
    (make-process
     :name "autocommit-git"
     :buffer tampon
     :command (append (list "git" "-C" root) args)
     :connection-type 'pipe
     :noquery t
     :sentinel
     (lambda (proc _evenement)
       (unless (process-live-p proc)
         (let ((code (process-exit-status proc))
               (sortie (with-current-buffer tampon (buffer-string))))
           (kill-buffer tampon)
           (funcall suite code sortie)))))
    ;; git introuvable, dossier disparu… : on poursuit la chaîne avec un échec
    (error (kill-buffer tampon)
           (funcall suite 127 (error-message-string err))))))

(defvar my/autocommit--etat (make-hash-table :test #'equal)
  "Dépôt → `en-cours' (un cycle tourne) ou `a-relancer' (sauvegarde pendant le cycle).")

(defun my/autocommit--fin (root)
  "Fin d'un cycle pour ROOT : relance une fois s'il y a eu des sauvegardes entre-temps."
  (if (eq (gethash root my/autocommit--etat) 'a-relancer)
      (progn (puthash root 'en-cours my/autocommit--etat)
             (my/autocommit--cycle root))
    (remhash root my/autocommit--etat)))

(defvar my/autocommit-style 'lignes
  "Contenu du message : `titre', `resume' (+/- par fichier) ou `lignes' (extrait).")

(defvar my/autocommit-max-lignes 6
  "Nombre maximal de lignes modifiées citées par fichier.")

(defvar my/autocommit-max-fichiers 10
  "Nombre maximal de fichiers détaillés dans le message.")

(defvar my/autocommit-max-largeur 100
  "Largeur maximale de chaque ligne citée (de chaque côté du « => »).")

(defun my/autocommit--apparier (moins plus)
  "Associe dans l'ordre les lignes MOINS et PLUS d'un même bloc du diff.
Une paire donne « -avant => +après » ; les lignes en surplus restent seules."
  (let (res)
    (while (or moins plus)
      (push (string-join (delq nil (list (pop moins) (pop plus))) " => ") res))
    (nreverse res)))

(defun my/autocommit--analyse (diff)
  "Analyse DIFF ; renvoie une liste de (FICHIER AJOUTS RETRAITS LIGNES)."
  (let (fichiers courant dans-bloc moins plus)
    (cl-flet ((vider ()
                (when courant
                  (setf (nth 3 courant)
                        (append (nth 3 courant)
                                (my/autocommit--apparier (nreverse moins)
                                                         (nreverse plus)))))
                (setq moins nil plus nil)))
      (dolist (l (split-string diff "\n"))
        (cond
         ((string-match "\\`diff --git .* \"?b/\\(.*?\\)\"?\\'" l)
          (let ((nom (match-string 1 l)))
            (vider)
            (setq courant (list nom 0 0 nil) dans-bloc nil)
            (push courant fichiers)))
         ((null courant))
         ((string-prefix-p "@@" l) (vider) (setq dans-bloc t))
         ((and dans-bloc (string-match-p "\\`[-+]" l))
          (let ((ajout (eq (aref l 0) ?+))
                (texte (truncate-string-to-width
                        l my/autocommit-max-largeur nil nil "…")))
            (cl-incf (nth (if ajout 1 2) courant))
            (unless (string-blank-p (substring l 1))
              (if ajout (push texte plus) (push texte moins)))))))
      (vider))
    (nreverse fichiers)))

(defun my/autocommit--message (diff)
  "Message de commit court construit depuis DIFF, selon `my/autocommit-style'."
  (let* ((fichiers (my/autocommit--analyse diff))
         (nb (length fichiers))
         (noms (mapcar (lambda (f) (file-name-nondirectory (car f))) fichiers)))
    (with-temp-buffer
      (insert (format "auto: %s%s (+%d -%d)\n"
                      (string-join (seq-take noms 2) ", ")
                      (if (> nb 2) (format " et %d autre(s)" (- nb 2)) "")
                      (apply #'+ (mapcar #'cadr fichiers))
                      (apply #'+ (mapcar #'caddr fichiers))))
      (unless (eq my/autocommit-style 'titre)
        (pcase-dolist (`(,nom ,plus ,moins ,lignes)
                       (seq-take fichiers my/autocommit-max-fichiers))
          (insert (format "\n%s (+%d -%d)\n" nom plus moins))
          (when (eq my/autocommit-style 'lignes)
            (dolist (l (seq-take lignes my/autocommit-max-lignes))
              (insert "  " l "\n"))
            (when (> (length lignes) my/autocommit-max-lignes)
              (insert (format "  … %d autre(s) ligne(s)\n"
                              (- (length lignes) my/autocommit-max-lignes))))))
        (when (> nb my/autocommit-max-fichiers)
          (insert (format "\n… %d autre(s) fichier(s)\n"
                          (- nb my/autocommit-max-fichiers)))))
      (buffer-string))))

(defun my/autocommit--commit (root statut diff ajout-ok)
  "Écrit le message court (d'après DIFF) et lance git commit dans ROOT.
STATUT est la sortie de git status ; AJOUT-OK est nil si git add a échoué."
  (let ((nb (length (split-string statut "\n" t)))
        (fichier-message (make-temp-file "autocommit-msg-")))
    (let ((coding-system-for-write 'utf-8-unix))
      (with-temp-file fichier-message
        (insert (my/autocommit--message diff))))
    (my/autocommit--git-async
     root (list "commit" "-q" "-F" fichier-message)
     (lambda (code sortie)
       (ignore-errors (delete-file fichier-message))
       (if (zerop code)
           (progn (my/autocommit--trace "commit créé : %d fichier(s)" nb)
                  (when ajout-ok (my/autocommit--reussite root)))
         (my/autocommit--echec root "commit" sortie))
       (my/autocommit--fin root)))))

(defun my/autocommit--cycle (root)
  "Un cycle asynchrone pour ROOT : add → status → diff → commit."
  (my/autocommit--trace "dépôt : %s" root)
  (my/autocommit--git-async
   root '("add" "-A")
   (lambda (code sortie)
     (let ((ajout-ok (zerop code)))
       (unless ajout-ok (my/autocommit--echec root "add" sortie))
       (my/autocommit--git-async
        root '("status" "--porcelain")
        (lambda (code sortie)
          (let ((statut (string-trim-right sortie)))
            (cond
             ((not (zerop code))
              (my/autocommit--echec root "status" sortie)
              (my/autocommit--fin root))
             ((string-empty-p statut)
              (my/autocommit--trace "aucun changement à commiter")
              (when ajout-ok (my/autocommit--reussite root))
              (my/autocommit--fin root))
             (t
              (my/autocommit--git-async
               root '("-c" "core.quotePath=false" "diff" "--cached" "-U0"
                      "--no-color" "--no-ext-diff" "--src-prefix=a/" "--dst-prefix=b/")
               (lambda (_code diff)
                 (my/autocommit--commit root statut diff ajout-ok))))))))))))

(defun my/autocommit-lancer (root)
  "Demande un commit asynchrone de ROOT (regroupé si un cycle tourne déjà)."
  (if (gethash root my/autocommit--etat)
      (puthash root 'a-relancer my/autocommit--etat)
    (puthash root 'en-cours my/autocommit--etat)
    (condition-case err
        (my/autocommit--cycle root)
      (error (remhash root my/autocommit--etat)
             (my/autocommit--echec root "(lancement)" (error-message-string err))))))

(defun my/autocommit-en-cours-p (&optional root)
  "Non nil si un commit tourne (pour ROOT, ou pour n'importe quel dépôt)."
  (if root (and (gethash root my/autocommit--etat) t)
    (> (hash-table-count my/autocommit--etat) 0)))

(defun my/autocommit-attendre (&optional delai)
  "Attend la fin des commits en cours, au plus DELAI secondes (10 par défaut).
Renvoie non nil si tout est terminé."
  (let ((limite (time-add (current-time) (or delai 10))))
    (while (and (my/autocommit-en-cours-p) (time-less-p (current-time) limite))
      (accept-process-output nil 0.05))
    (not (my/autocommit-en-cours-p))))

;;;; Hooks

(defun my/autocommit-after-save ()
  "Lance, sans attendre, le commit du dépôt du fichier sauvegardé."
  (when buffer-file-name
    (let ((root (my/autocommit--racine (expand-file-name buffer-file-name))))
      (when root (my/autocommit-lancer root)))))

(defun my/autocommit--avant-sortie ()
  "En quittant Emacs : laisse aux commits en cours le temps de finir."
  (when (my/autocommit-en-cours-p)
    (my/autocommit-attendre my/autocommit-delai-sortie)))

(add-hook 'after-save-hook #'my/autocommit-after-save)
(add-hook 'kill-emacs-hook #'my/autocommit--avant-sortie)

(provide 'my-autocommit)

;;; my-autocommit.el ends here
