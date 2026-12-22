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
;;    M-§   insérer un lien Org-roam vers n'importe quel nœud
;;    La liste s'ouvre au curseur, filtrée par le mot déjà tapé ; la même touche
;;    passe au nœud suivant, RET insère le lien. Si du texte est sélectionné :
;;    choix dans le minibuffer, et la sélection devient le texte du lien.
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

(defvar my/completion--liste-roam nil
  "(COMMANDE . TABLE) : dernière liste de nœuds ouverte par M-. ou M-§.")

(defun my/completion--noeuds-table (noeuds)
  "Alist (TITRE . NOEUD) de NOEUDS, titres rendus uniques.
Un titre porté par plusieurs nœuds est suivi du nom de son fichier, puis, si
cela ne suffit pas, du début de son ID."
  (let ((nb-titres (make-hash-table :test #'equal))
        (vus (make-hash-table :test #'equal))
        table)
    (dolist (n noeuds)
      (cl-incf (gethash (org-roam-node-title n) nb-titres 0)))
    (dolist (n noeuds (nreverse table))
      (let ((nom (org-roam-node-title n)))
        (when (> (gethash nom nb-titres) 1)
          (setq nom (format "%s (%s)" nom
                            (file-name-nondirectory (org-roam-node-file n)))))
        (when (gethash nom vus)
          (setq nom (format "%s #%s" nom
                            (substring (org-roam-node-id n)
                                       0 (min 8 (length (org-roam-node-id n)))))))
        (puthash nom t vus)
        (push (cons nom n) table)))))

(defun my/completion--inserer-lien (nom table)
  "Remplace NOM, juste avant le point, par un lien vers son nœud dans TABLE."
  (when-let ((noeud (cdr (assoc nom table))))
    (let ((id (org-roam-node-id noeud))
          (texte (org-roam-node-formatted noeud)))
      (delete-region (- (point) (length nom)) (point))
      (insert (org-link-make-string (concat "id:" id) texte))
      (run-hook-with-args 'org-roam-post-node-insert-hook id texte))))

(defun my/completion--liste-roam-p (commande)
  "Non nil si la liste de complétion ouverte est celle de COMMANDE (M-. ou M-§)."
  (and completion-in-region-mode
       (eq commande (car my/completion--liste-roam))
       (eq (nth 2 completion-in-region--data) (cdr my/completion--liste-roam))))

(defun my/completion--debut-saisie ()
  "Début du texte qui filtre la liste des nœuds.
Début du mot avant le point, sinon le point. Si une liste de nœuds est déjà
ouverte (passage de M-. à M-§ ou l'inverse), son début est conservé."
  (let ((bornes (bounds-of-thing-at-point 'word)))
    (cond ((my/completion--liste-roam-p (car my/completion--liste-roam))
           (car completion-in-region--data))
          ((and bornes (< (car bornes) (point))) (car bornes))
          (t (point)))))

(defun my/completion--noeuds-capf (debut table)
  "Source `completion-at-point' : nœuds de TABLE filtrés par le texte depuis DEBUT.
DEBUT est fixé à l'ouverture de la liste : un titre contient des espaces, et la
liste se fermerait si le début était recalculé à chaque mot."
  (when (<= debut (point))
    (list debut (point) table
          :annotation-function
          (lambda (nom)
            (when-let ((noeud (cdr (assoc nom table))))
              (concat "  " (file-name-nondirectory (org-roam-node-file noeud)))))
          :exit-function
          (lambda (nom _etat) (my/completion--inserer-lien nom table)))))

(defun my/completion--ouvrir-liste-roam (commande &optional filtre)
  "Ouvre au curseur la liste des nœuds acceptés par FILTRE (nil : tous).
COMMANDE est la commande appelante : sa touche fait défiler cette liste.
Si du texte est sélectionné, `org-roam-node-insert' en fait le texte du lien."
  (require 'org-roam nil t)
  (if (use-region-p)
      (org-roam-node-insert filtre)
    (let* ((noeuds (org-roam-node-list))
           (table (my/completion--noeuds-table
                   (if filtre (cl-remove-if-not filtre noeuds) noeuds)))
           (debut (my/completion--debut-saisie))
           (completion-at-point-functions
            (list (lambda () (my/completion--noeuds-capf debut table)))))
      (setq my/completion--liste-roam (cons commande table))
      (completion-at-point))))

(defun my/roam-inserer-lien-gtd ()
  "Insère un lien Org-roam vers un nœud de MesProjets.txt ou de Reference*.txt."
  (interactive)
  (my/completion--ouvrir-liste-roam #'my/roam-inserer-lien-gtd
                                    #'my/completion--noeud-restreint-p))

(defun my/roam-inserer-lien-tous ()
  "Insère un lien Org-roam vers n'importe quel nœud."
  (interactive)
  (my/completion--ouvrir-liste-roam #'my/roam-inserer-lien-tous))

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

(defun my/completion--liste-gtd-p ()
  "Non nil si la liste de complétion ouverte est celle des mots de M-/."
  (and completion-in-region-mode
       my/completion--cache
       (eq (nth 2 completion-in-region--data) (cddr my/completion--cache))))

;;;; Liste Corfu ouverte : la touche qui l'a ouverte passe au suivant

;; Sans cela, la touche relance la complétion et Corfu rouvre la liste sans
;; élément sélectionné. Sur une autre liste (ouverte par Doom pendant la frappe,
;; ou par une autre de ces touches), le filtre laisse la touche à sa commande
;; habituelle : elle ouvre sa propre liste.
(defun my/completion--suivant-si (test)
  "Liaison de touche : `corfu-next' si TEST (sans argument) est non nil."
  `(menu-item "Suivant" corfu-next
    :filter ,(lambda (commande) (when (funcall test) commande))))

(after! corfu
  (define-key corfu-map (kbd "M-/")
              (my/completion--suivant-si #'my/completion--liste-gtd-p))
  (define-key corfu-map (kbd "M-.")
              (my/completion--suivant-si
               (lambda () (my/completion--liste-roam-p #'my/roam-inserer-lien-gtd))))
  (define-key corfu-map (kbd "M-§")
              (my/completion--suivant-si
               (lambda () (my/completion--liste-roam-p #'my/roam-inserer-lien-tous)))))

(provide 'my-completion)
;;; my-completion.el ends here
