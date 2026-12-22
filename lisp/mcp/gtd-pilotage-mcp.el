;;; gtd-pilotage-mcp.el --- Serveur MCP « gtd-pilotage » -*- lexical-binding: t; -*-

;; Contextes bornés : Pilotage de l'attention (lisp/pilotage/) et
;; Référentiel des tags (ListeTag, lue par lisp/audit/gtd-audit.el).
;; Lecture seule. Les titres sous un HeadingToReview ne sortent jamais
;; (ExclusionToReview).
;; Activation par le client MCP :
;;   emacs-mcp-stdio.sh --server-id=gtd-pilotage \
;;     --init-function=gtd-pilotage-mcp-enable --stop-function=gtd-pilotage-mcp-disable

(require 'mcp-gtd-commun)
(require 'org-agenda)
(require 'gtd-audit)

(defconst gtd-pilotage-mcp-id "gtd-pilotage")

(defconst gtd-pilotage-mcp-vues '("ea" "ep" "et" "ec" "ew" "ed")
  "Vues d'agenda exposées (voir `org-agenda-custom-commands' dans my-agenda.el).")

;;; HeadingProjet et BilanProjet

(defun gtd-pilotage-mcp-lister-projets ()
  "Tous les HeadingProjet avec leur priorité et leur BilanProjet."
  (mcp-gtd-commun-protege
    (mcp-gtd-commun-lignes
     (cl-mapcan
      (lambda (fichier)
        (mcp-gtd-commun-avec-fichier fichier
          (delq nil
                (org-map-entries
                 (lambda ()
                   (unless (mcp-gtd-commun-sous-toreview-p)
                     (format "%s|%s|%s|%s|%s"
                             (mcp-gtd-commun-relatif fichier)
                             (org-get-heading t t t t)
                             (or (org-entry-get nil "PRIORITY") "")
                             (my/agenda--bilan-projet)
                             (or (org-entry-get nil "DEADLINE") ""))))
                 "TODO=\"PROJET\"" 'file))))
      (mcp-gtd-commun-fichiers-gtd))
     "Aucun PROJET.")))

;;; Actions par TagActeur / TagContributeur

(defun gtd-pilotage-mcp--noms (tag)
  "Couple (TagActeur . TagContributeur) pour TAG, avec ou sans @."
  (let ((nom (string-remove-prefix "@" (string-trim (or tag "")))))
    (when (string-empty-p nom) (mcp-gtd-commun-erreur "TagActeur vide"))
    (cons (concat "@" nom) nom)))

(defun gtd-pilotage-mcp-actions-par-acteur (tag_acteur)
  "Entry ouvertes portant le TagActeur ou le TagContributeur (héritage inclus).

MCP Parameters:
  tag_acteur - TagActeur, avec ou sans @ (par exemple @AbdelhalimBENJMILA)"
  (mcp-gtd-commun-protege
    (let* ((noms (gtd-pilotage-mcp--noms tag_acteur))
           (acteur (car noms)) (contributeur (cdr noms)))
      (mcp-gtd-commun-lignes
       (cl-mapcan
        (lambda (fichier)
          (mcp-gtd-commun-avec-fichier fichier
            (delq nil
                  (org-map-entries
                   (lambda ()
                     (let ((tags (org-get-tags)) (etat (org-get-todo-state)))
                       (when (and etat (not (member etat org-done-keywords))
                                  (or (member acteur tags) (member contributeur tags))
                                  (not (mcp-gtd-commun-sous-toreview-p)))
                         (format "%s|%s|%s|%s|%s"
                                 etat (org-get-heading t t t t)
                                 (if (member acteur tags) "TagActeur" "TagContributeur")
                                 (mcp-gtd-commun-planification)
                                 (mcp-gtd-commun-relatif fichier)))))
                   nil 'file))))
        (mcp-gtd-commun-fichiers-gtd))
       (format "Aucune action ouverte pour %s." acteur)))))

;;; Référentiel des tags

(defun gtd-pilotage-mcp-chercher-tag (texte)
  "Entrées de la ListeTag dont le Tag ou le Mail contient TEXTE.

MCP Parameters:
  texte - partie du nom du tag ou du mail (insensible à la casse)"
  (mcp-gtd-commun-protege
    (unless gtd-audit--csv-loaded (gtd-audit-load-tags))
    (when gtd-audit--csv-error
      (mcp-gtd-commun-erreur "ErreurConfiguration allTag.csv : %s" gtd-audit--csv-error))
    (let ((case-fold-search t) (motif (regexp-quote (string-trim (or texte "")))))
      (mcp-gtd-commun-lignes
       (cl-loop for (tag mail type) in my-variable-all-tag
                when (or (string-match-p motif tag) (string-match-p motif (or mail "")))
                collect (format "%s;%s;%s" tag mail type))
       "Aucun tag trouvé."))))

;;; Vues d'agenda

(defun gtd-pilotage-mcp--ligne-exclue-p ()
  "Non nil si la ligne d'agenda au point pointe sous un HeadingToReview."
  (let ((m (or (get-text-property (point) 'org-hd-marker)
               (get-text-property (point) 'org-marker))))
    (and (markerp m) (marker-buffer m)
         (with-current-buffer (marker-buffer m)
           (org-with-wide-buffer (goto-char m) (mcp-gtd-commun-sous-toreview-p))))))

(defun gtd-pilotage-mcp-vue-agenda (touche)
  "Texte d'une vue d'agenda personnalisée.

MCP Parameters:
  touche - ea (Eisenhower tout), ep (Personnel), et (Travail), ec (Actions du jour #A), ew (Weekly review), ed (Détente)"
  (mcp-gtd-commun-protege
    (unless (member touche gtd-pilotage-mcp-vues)
      (mcp-gtd-commun-erreur "Vue inconnue : %s (attendu : %s)" touche
                             (string-join gtd-pilotage-mcp-vues ", ")))
    (let ((org-agenda-buffer-name "*gtd-mcp-agenda*")
          (org-agenda-sticky nil)
          (org-agenda-files (mcp-gtd-commun-fichiers-gtd))
          lignes)
      (save-window-excursion
        (org-agenda nil touche)
        (with-current-buffer org-agenda-buffer-name
          (goto-char (point-min))
          (while (not (eobp))
            (unless (gtd-pilotage-mcp--ligne-exclue-p)
              (push (buffer-substring-no-properties (line-beginning-position)
                                                    (line-end-position))
                    lignes))
            (forward-line 1))
          (kill-buffer)))
      (mcp-gtd-commun-lignes (nreverse lignes) "Vue vide."))))

(defun gtd-pilotage-mcp-enable ()
  "Active le serveur MCP gtd-pilotage."
  (mcp-gtd-commun-enregistrer
   gtd-pilotage-mcp-id
   :instructions "Pilotage GTD : HeadingProjet et leur BilanProjet (actif/futur/aucune), actions par TagActeur (@Nom = responsable) ou TagContributeur (Nom = associé), vues d'agenda Eisenhower et Weekly review, ListeTag (allTag.csv). Lecture seule."
   :tools
   (list (list #'gtd-pilotage-mcp-lister-projets :id "lister_projets" :read-only t
               :title "Lister les projets"
               :description "HeadingProjet : fichier|titre|priorité|BilanProjet|DEADLINE")
         (list #'gtd-pilotage-mcp-actions-par-acteur :id "actions_par_acteur" :read-only t
               :title "Actions d'une personne"
               :description "Entry ouvertes d'un TagActeur : état|titre|rôle|SCHEDULED|DEADLINE|fichier")
         (list #'gtd-pilotage-mcp-chercher-tag :id "chercher_tag" :read-only t
               :title "Chercher un tag"
               :description "Recherche dans la ListeTag (allTag.csv) : Tag;Mail;TypeTag")
         (list #'gtd-pilotage-mcp-vue-agenda :id "vue_agenda" :read-only t
               :title "Vue d'agenda"
               :description "Texte d'une vue d'agenda personnalisée (Eisenhower, Weekly review…)"))))

(defun gtd-pilotage-mcp-disable ()
  "Désactive le serveur MCP gtd-pilotage."
  (mcp-gtd-commun-desenregistrer gtd-pilotage-mcp-id))

(provide 'gtd-pilotage-mcp)
;;; gtd-pilotage-mcp.el ends here
