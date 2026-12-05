;;; gtd-tags-mcp.el --- Serveur MCP « gtd-tags » (MesProjets perso et pro) -*- lexical-binding: t; -*-

;; Contexte borné : Référentiel des tags, vu À TRAVERS LES DEUX ESPACES
;; (perso et pro). Les autres serveurs ne voient que le profil courant
;; (`org-directory') ; celui-ci cherche les Tag dans le FichierMesProjets
;; de chaque espace, quel que soit le profil (MY_ENV) d'Emacs.
;; Lecture seule. Aucun chemin n'est fourni par le client : seuls les
;; fichiers déclarés dans `gtd-tags-mcp-espaces' sont lus.
;; Activation par le client MCP :
;;   emacs-mcp-stdio.sh --server-id=gtd-tags \
;;     --init-function=gtd-tags-mcp-enable --stop-function=gtd-tags-mcp-disable

(require 'mcp-gtd-commun)

(defconst gtd-tags-mcp-id "gtd-tags")

(defun gtd-tags-mcp--espaces-par-defaut ()
  "Espaces perso et pro calculés depuis `my/env-profils' pour le système courant."
  (let ((windows-p (string= (getenv "MSYSTEM") "MINGW64")))
    (delq nil
          (mapcar
           (lambda (espace)
             (let ((profil (cdr (assoc (list windows-p (cdr espace))
                                       (bound-and-true-p my/env-profils)))))
               (when profil
                 (cons (car espace)
                       (expand-file-name "RoamNotes/" (concat (nth 0 profil) (nth 1 profil)))))))
           '(("perso" . t) ("pro" . nil))))))

(defvar gtd-tags-mcp-espaces (gtd-tags-mcp--espaces-par-defaut)
  "Alist ESPACE → RoamNotes/ de l'espace (contient MesProjets.txt et allTag.csv).")

(defvar gtd-tags-mcp-fichier "MesProjets.txt"
  "Nom du FichierMesProjets dans chaque espace.")

;;; Accès aux espaces

(defun gtd-tags-mcp--choisir (espace)
  "Espaces ciblés par ESPACE : perso, pro ou tous (défaut)."
  (let ((e (downcase (string-trim (or espace "")))))
    (cond ((member e '("" "tous")) gtd-tags-mcp-espaces)
          ((assoc e gtd-tags-mcp-espaces) (list (assoc e gtd-tags-mcp-espaces)))
          (t (mcp-gtd-commun-erreur "Espace inconnu : %s (attendu : %s ou tous)" espace
                                    (string-join (mapcar #'car gtd-tags-mcp-espaces) ", "))))))

(defun gtd-tags-mcp--mes-projets (dossier)
  (expand-file-name gtd-tags-mcp-fichier dossier))

(defun gtd-tags-mcp--liste-tag (dossier)
  "Tags déclarés dans l'allTag.csv de DOSSIER (nil si absent)."
  (let ((csv (expand-file-name "allTag.csv" dossier)))
    (when (file-readable-p csv)
      (with-temp-buffer
        (insert-file-contents csv)
        (delq nil (mapcar (lambda (l) (let ((tag (car (split-string l ";"))))
                                        (unless (or (string-empty-p tag) (equal tag "Tag")) tag)))
                          (split-string (buffer-string) "\n" t "[ \t\r]+")))))))

(defmacro gtd-tags-mcp--dans-chaque (espace var-nom &rest body)
  "Pour chaque espace de ESPACE dont MesProjets existe, lie VAR-NOM et exécute BODY
dans son buffer. Renvoie la concaténation des listes produites."
  (declare (indent 2))
  `(cl-mapcan
    (lambda (paire)
      (let ((,var-nom (car paire)) (fichier (gtd-tags-mcp--mes-projets (cdr paire))))
        (when (file-regular-p fichier)
          (mcp-gtd-commun-avec-fichier fichier ,@body))))
    (gtd-tags-mcp--choisir ,espace)))

;;; Outils

(defun gtd-tags-mcp-espaces-disponibles ()
  "Espaces connus, avec le chemin de leur FichierMesProjets et sa présence."
  (mcp-gtd-commun-protege
    (mcp-gtd-commun-lignes
     (mapcar (lambda (p)
               (let ((f (gtd-tags-mcp--mes-projets (cdr p))))
                 (format "%s|%s|%s" (car p) f (if (file-regular-p f) "présent" "absent"))))
             gtd-tags-mcp-espaces)
     "Aucun espace configuré.")))

(defun gtd-tags-mcp--correspond-p (tag tags)
  "Non nil si TAG (forme exacte, @ compris) est dans TAGS, sans tenir compte de la casse."
  (cl-some (lambda (x) (string= (downcase x) (downcase tag))) tags))

(defun gtd-tags-mcp-rechercher-tag (tag espace)
  "Heading de MesProjets portant TAG (héritage inclus), dans un espace ou les deux.

MCP Parameters:
  tag - tag exact, par exemple @AbdelhalimBENJMILA, AbdelhalimBENJMILA ou @P
  espace - perso, pro ou tous"
  (mcp-gtd-commun-protege
    (let ((tag (string-trim (or tag ""))))
      (when (string-empty-p tag) (mcp-gtd-commun-erreur "Tag vide"))
      (mcp-gtd-commun-lignes
       (gtd-tags-mcp--dans-chaque espace nom
         (delq nil
               (org-map-entries
                (lambda ()
                  (let ((tags (org-get-tags)))
                    (when (and (gtd-tags-mcp--correspond-p tag tags)
                               (not (mcp-gtd-commun-sous-toreview-p)))
                      (format "%s|%s|%s|%s|%s|%d"
                              nom (or (org-get-todo-state) "")
                              (org-get-heading t t t t)
                              (if (gtd-tags-mcp--correspond-p tag (org-get-tags nil t))
                                  "local" "hérité")
                              (mcp-gtd-commun-planification)
                              (line-number-at-pos)))))
                nil 'file)))
       (format "Aucun Heading avec le tag %s." tag)))))

(defun gtd-tags-mcp-lister-tags (espace)
  "Tags utilisés dans MesProjets (tags locaux), avec leur nombre et leur déclaration.

MCP Parameters:
  espace - perso, pro ou tous"
  (mcp-gtd-commun-protege
    (mcp-gtd-commun-lignes
     (cl-mapcan
      (lambda (paire)
        (let* ((dossier (cdr paire))
               (fichier (gtd-tags-mcp--mes-projets dossier))
               (declares (gtd-tags-mcp--liste-tag dossier))
               (compte (make-hash-table :test #'equal)))
          (when (file-regular-p fichier)
            (mcp-gtd-commun-avec-fichier fichier
              (org-map-entries
               (lambda ()
                 (unless (mcp-gtd-commun-sous-toreview-p)
                   (dolist (tg (org-get-tags nil t))
                     (puthash tg (1+ (gethash tg compte 0)) compte))))
               nil 'file))
            (let (lignes)
              (maphash (lambda (tg n)
                         (push (format "%s|%s|%d|%s" (car paire) tg n
                                       (if (member tg declares) "déclaré" "NON déclaré"))
                               lignes))
                       compte)
              (sort lignes #'string<)))))
      (gtd-tags-mcp--choisir espace))
     "Aucun tag utilisé.")))

(defun gtd-tags-mcp-enable ()
  "Active le serveur MCP gtd-tags."
  (mcp-gtd-commun-enregistrer
   gtd-tags-mcp-id
   :instructions "Recherche de Tag dans les FichierMesProjets des espaces perso et pro, quel que soit le profil d'Emacs. Un TagActeur s'écrit @Nom (responsable), un TagContributeur Nom (associé) ; la recherche est exacte sur le tag donné et tient compte de l'héritage. Lecture seule."
   :tools
   (list (list #'gtd-tags-mcp-espaces-disponibles :id "espaces" :read-only t
               :title "Espaces perso et pro"
               :description "Espaces connus : espace|chemin de MesProjets|présent ou absent")
         (list #'gtd-tags-mcp-rechercher-tag :id "rechercher_tag" :read-only t
               :title "Rechercher un tag"
               :description "Heading portant un tag : espace|état|titre|local ou hérité|SCHEDULED|DEADLINE|ligne")
         (list #'gtd-tags-mcp-lister-tags :id "lister_tags" :read-only t
               :title "Lister les tags utilisés"
               :description "Tags locaux utilisés : espace|tag|nombre|déclaré dans allTag.csv ou non"))))

(defun gtd-tags-mcp-disable ()
  "Désactive le serveur MCP gtd-tags."
  (mcp-gtd-commun-desenregistrer gtd-tags-mcp-id))

(provide 'gtd-tags-mcp)
;;; gtd-tags-mcp.el ends here
