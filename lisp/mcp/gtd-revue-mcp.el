;;; gtd-revue-mcp.el --- Serveur MCP « gtd-revue » (AuditIA) -*- lexical-binding: t; -*-

;; Contexte borné : Revue critique (AuditIA). L'auditeur, c'est le client
;; (Claude) : ce serveur lui fournit son référentiel et sa mémoire.
;;  - ressources : ReglesAuditGTD-BasicRule.md, ReglesAuditGTD-IA.md,
;;    dernier FichierWeeklyReview, FichierWeeklyReview d'une semaine donnée ;
;;  - outils : nom de la weekly de la semaine, dernière weekly.
;; Lecture seule : le FichierWeeklyReview n'est pas un fichier GTD, il est
;; enregistré par l'utilisateur.
;; Activation par le client MCP :
;;   emacs-mcp-stdio.sh --server-id=gtd-revue \
;;     --init-function=gtd-revue-mcp-enable --stop-function=gtd-revue-mcp-disable

(require 'mcp-gtd-commun)

(defconst gtd-revue-mcp-id "gtd-revue")

(defvar gtd-revue-mcp-regles-dir
  (expand-file-name "../../docs/ddd/references/"
                    (file-name-directory (or load-file-name buffer-file-name)))
  "Dossier des référentiels ReglesAuditGTD-*.md (dans le dépôt de la config).")

(defvar gtd-revue-mcp-weekly-dir
  (expand-file-name "WeeklyReview/" (or (bound-and-true-p gtd-directory) org-directory))
  "Dossier des FichierWeeklyReview archivés (WeeklyReview-AAAA-Www.org).")

(defconst gtd-revue-mcp--weekly-re "\\`WeeklyReview-\\([0-9]\\{4\\}-W[0-9]\\{2\\}\\)\\.org\\'")

(defun gtd-revue-mcp--lire (fichier)
  (unless (file-readable-p fichier)
    (mcp-gtd-commun-erreur "Fichier introuvable : %s" fichier))
  (with-temp-buffer (insert-file-contents fichier) (buffer-string)))

(defun gtd-revue-mcp--regle (nom)
  (gtd-revue-mcp--lire (expand-file-name nom gtd-revue-mcp-regles-dir)))

(defun gtd-revue-mcp-nom-weekly-courante ()
  "Nom du FichierWeeklyReview de la semaine ISO courante."
  (format-time-string "WeeklyReview-%G-W%V.org"))

(defun gtd-revue-mcp--weeklies ()
  "FichierWeeklyReview archivés, du plus ancien au plus récent."
  (when (file-directory-p gtd-revue-mcp-weekly-dir)
    (sort (directory-files gtd-revue-mcp-weekly-dir nil gtd-revue-mcp--weekly-re)
          #'string<)))

(defun gtd-revue-mcp-weekly-derniere ()
  "Dernière WeeklyReview archivée (nom puis contenu), ou AUCUNE."
  (mcp-gtd-commun-protege
    (let ((derniere (car (last (gtd-revue-mcp--weeklies)))))
      (if (not derniere)
          "AUCUNE (première weekly ?)"
        (concat "# " derniere "\n\n"
                (gtd-revue-mcp--lire (expand-file-name derniere gtd-revue-mcp-weekly-dir)))))))

(defun gtd-revue-mcp--weekly-semaine (params)
  "Ressource gabarit : WeeklyReview de la semaine PARAMS[semaine] (AAAA-Www)."
  (let ((semaine (alist-get "semaine" params nil nil #'string=)))
    (unless (and semaine (string-match-p "\\`[0-9]\\{4\\}-W[0-9]\\{2\\}\\'" semaine))
      (mcp-gtd-commun-erreur "Semaine attendue au format AAAA-Www : %s" semaine))
    (gtd-revue-mcp--lire (expand-file-name (format "WeeklyReview-%s.org" semaine)
                                           gtd-revue-mcp-weekly-dir))))

(defun gtd-revue-mcp-enable ()
  "Active le serveur MCP gtd-revue."
  (mcp-gtd-commun-enregistrer
   gtd-revue-mcp-id
   :instructions "AuditIA de la WeeklyReview. Avant toute analyse : lire gtd://regles/ia (ton référentiel) et gtd://regles/basic (conventions à ne jamais remettre en cause), puis la dernière weekly. Les faits viennent des serveurs gtd-audit et gtd-pilotage ; sans donnée, écrire NON VERIFIABLE AVEC LES DONNEES FOURNIES. Le livrable est un fichier Org nommé par nom_weekly_courante."
   :tools
   (list (list #'gtd-revue-mcp-nom-weekly-courante :id "nom_weekly_courante" :read-only t
               :title "Nom de la weekly"
               :description "Nom du FichierWeeklyReview de la semaine ISO courante")
         (list #'gtd-revue-mcp-weekly-derniere :id "weekly_derniere" :read-only t
               :title "Dernière weekly"
               :description "Dernière WeeklyReview archivée (consignes, réponses, observations ouvertes)"))
   :resources
   (list (list "gtd://regles/basic" (lambda () (gtd-revue-mcp--regle "ReglesAuditGTD-BasicRule.md"))
               :name "Règles formelles (BasicRule)" :mime-type "text/markdown")
         (list "gtd://regles/ia" (lambda () (gtd-revue-mcp--regle "ReglesAuditGTD-IA.md"))
               :name "Référentiel de l'AuditIA" :mime-type "text/markdown")
         (list "gtd://weekly/derniere" #'gtd-revue-mcp-weekly-derniere
               :name "Dernière WeeklyReview" :mime-type "text/plain")
         (list "gtd://weekly/{semaine}" #'gtd-revue-mcp--weekly-semaine
               :name "WeeklyReview d'une semaine (AAAA-Www)" :mime-type "text/plain"))))

(defun gtd-revue-mcp-disable ()
  "Désactive le serveur MCP gtd-revue."
  (mcp-gtd-commun-desenregistrer gtd-revue-mcp-id))

(provide 'gtd-revue-mcp)
;;; gtd-revue-mcp.el ends here
