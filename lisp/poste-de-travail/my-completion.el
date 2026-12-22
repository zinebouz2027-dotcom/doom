;;; my-completion.el --- Complétion (minibuffer et fichiers) -*- lexical-binding: t; -*-

;;; Commentary:
;; Sous-domaine générique « Poste de travail ». Tout ce qui touche à la
;; complétion est ici :
;;
;;  Minibuffer (vertico + orderless, imposés par Doom)
;;    mes pro   recherche exacte, plusieurs mots, dans n'importe quel ordre
;;    ~mepr     recherche approximative pour ce morceau (orderless-flex)
;;
;;  Dans les fichiers Org
;;    M-.   insérer un lien Org-roam vers un nœud de MesProjets.txt ou
;;          Reference*.txt seulement
;;    M-§   insérer un lien Org-roam vers n'importe quel nœud (recherche complète)
;;
;;  Partout
;;    M-/   compléter un mot avec les mots des fichiers de `org-directory'
;;          (GTD/RoamNotes, SANS les sous-dossiers), sans proposer de liens
;;          Org-roam ni le texte des liens ; M-/ de nouveau : mot suivant

;;; Code:

(require 'cl-lib)
(require 'subr-x)

(setq completion-ignore-case t)

;;;; Minibuffer : recherche approximative à la demande (~motif)

;; Avec vertico, Doom impose le style orderless (après config.el) : un
;; `(setq completion-styles '(flex))' serait écrasé. On garde orderless et on
;; ajoute la recherche approximative À LA DEMANDE avec le préfixe ~.
(defun my/orderless-flex-tilde (motif _index _total)
  "Morceau MOTIF commençant par ~ : recherche approximative (orderless-flex).
Un ~ seul reste un caractère ordinaire."
  (when (and (string-prefix-p "~" motif) (> (length motif) 1))
    `(orderless-flex . ,(substring motif 1))))

(after! orderless
  (add-to-list 'orderless-style-dispatchers #'my/orderless-flex-tilde))

;;;; Fichiers Org : liens Org-roam restreints (M-.) ou complets (M-§)

(defvar my/completion-fichiers-roam-restreints
  '("\\`MesProjets\\.txt\\'" "\\`Reference.*\\.txt\\'")
  "Noms de fichiers (expressions régulières) des nœuds proposés par M-.")

(defun my/completion--fichier-restreint-p (fichier)
  "Non nil si FICHIER (chemin) est MesProjets.txt ou un Reference*.txt."
  (and fichier
       (let ((nom (file-name-nondirectory fichier)))
         (cl-some (lambda (re) (string-match-p re nom))
                  my/completion-fichiers-roam-restreints))))

(defun my/completion--noeud-restreint-p (noeud)
  "Filtre Org-roam : NOEUD appartient à MesProjets.txt ou à un Reference*.txt."
  (my/completion--fichier-restreint-p (org-roam-node-file noeud)))

(defun my/roam-inserer-lien-gtd ()
  "Insère un lien Org-roam vers un nœud de MesProjets.txt ou de Reference*.txt."
  (interactive)
  (org-roam-node-insert #'my/completion--noeud-restreint-p))

(defun my/roam-inserer-lien-tous ()
  "Insère un lien Org-roam vers n'importe quel nœud (recherche complète)."
  (interactive)
  (org-roam-node-insert))

(after! org
  (define-key org-mode-map (kbd "M-.") #'my/roam-inserer-lien-gtd)
  (define-key org-mode-map (kbd "M-§") #'my/roam-inserer-lien-tous))

;;;; Partout : mots des fichiers de org-directory (M-/)

(defvar my/completion-mots-longueur-min 4
  "Longueur minimale d'un mot proposé par M-/.")

(defvar my/completion--cache nil
  "(DOSSIER SIGNATURE . MOTS) : mots de `org-directory' et date des fichiers lus.")

(defconst my/completion--lien-re
  "\\[\\[[^]]*\\]\\(?:\\[[^]]*\\]\\)?\\]"
  "Lien Org : [[cible]] ou [[cible][texte]] (dont les liens Org-roam id:/roam:).")

(defun my/completion--fichiers ()
  "Fichiers .txt et .org directement dans `org-directory' (sans sous-dossiers)."
  (when (and org-directory (file-directory-p org-directory))
    (cl-remove-if-not #'file-regular-p
                      (directory-files org-directory t "\\.\\(?:txt\\|org\\)\\'"))))

(defun my/completion--signature (fichiers)
  "Liste (FICHIER . DATE-DE-MODIFICATION) : change si un fichier change."
  (mapcar (lambda (f) (cons f (file-attribute-modification-time (file-attributes f))))
          fichiers))

(defun my/completion--mots-du-texte (texte table)
  "Ajoute à TABLE les mots de TEXTE, liens Org retirés."
  (let ((propre (replace-regexp-in-string my/completion--lien-re " " texte))
        (re (format "[[:alpha:]][[:alpha:]'’-]\\{%d,\\}" (1- my/completion-mots-longueur-min)))
        (debut 0))
    (while (string-match re propre debut)
      (puthash (match-string 0 propre) t table)
      (setq debut (match-end 0)))))

(defun my/completion-mots ()
  "Mots des fichiers de `org-directory' (sans sous-dossiers), mis en cache."
  (let* ((fichiers (my/completion--fichiers))
         (signature (my/completion--signature fichiers)))
    (unless (and my/completion--cache
                 (equal (car my/completion--cache) org-directory)
                 (equal (cadr my/completion--cache) signature))
      (let ((table (make-hash-table :test #'equal)))
        (dolist (f fichiers)
          (with-temp-buffer
            (insert-file-contents f)
            (my/completion--mots-du-texte (buffer-string) table)))
        (setq my/completion--cache
              (cons org-directory (cons signature (hash-table-keys table))))))
    (cddr my/completion--cache)))

(defun my/completion-mots-capf ()
  "Fonction `completion-at-point' : mots de `org-directory', sans liens."
  (let ((bornes (bounds-of-thing-at-point 'word)))
    (when bornes
      (list (car bornes) (cdr bornes) (my/completion-mots)
            :exclusive 'no))))

(defun my/completer-mot-gtd ()
  "Complète le mot au point avec les mots des fichiers de `org-directory'.
Seule source utilisée : ni liens Org-roam, ni autres complétions."
  (interactive)
  (let ((completion-at-point-functions (list #'my/completion-mots-capf)))
    (completion-at-point)))

(global-set-key (kbd "M-/") #'my/completer-mot-gtd)

;; Liste Corfu ouverte : M-/ passe au mot suivant. Sans cela, M-/ relance la
;; complétion et Corfu rouvre la liste sans mot sélectionné.
(defun my/completion--liste-gtd-p ()
  "Non nil si la liste de complétion ouverte est celle des mots de M-/."
  (and completion-in-region-mode
       my/completion--cache
       (eq (nth 2 completion-in-region--data) (cddr my/completion--cache))))

;; Le filtre laisse M-/ global sur les autres listes (ouvertes par Doom pendant
;; la frappe) : le premier M-/ y propose les mots GTD, les suivants défilent.
(after! corfu
  (define-key corfu-map (kbd "M-/")
              `(menu-item "Mot GTD suivant" corfu-next
                :filter ,(lambda (commande)
                           (when (my/completion--liste-gtd-p) commande)))))

(provide 'my-completion)
;;; my-completion.el ends here
