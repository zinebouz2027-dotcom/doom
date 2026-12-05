;;; gtd-audit-mcp.el --- Serveur MCP « gtd-audit » (AuditFormel) -*- lexical-binding: t; -*-

;; Contexte borné : AuditFormel (lisp/audit/gtd-audit.el).
;; Lecture seule. Expose les Violation des RULE-… de BasicRule.
;; Activation par le client MCP :
;;   emacs-mcp-stdio.sh --server-id=gtd-audit \
;;     --init-function=gtd-audit-mcp-enable --stop-function=gtd-audit-mcp-disable

(require 'mcp-gtd-commun)
(require 'gtd-audit)

(defconst gtd-audit-mcp-id "gtd-audit")

(defun gtd-audit-mcp--violations (fichier)
  "Lignes « fichier:ligne|RULE-…|explication » de l'audit de FICHIER."
  (mcp-gtd-commun-avec-fichier fichier
    (let ((rel (mcp-gtd-commun-relatif fichier)))
      (append
       (when gtd-audit--csv-error
         (list (format "CONFIG|CSV|%s" gtd-audit--csv-error)))
       (mapcar (pcase-lambda (`(,marqueur ,regle ,message))
                 (format "%s:%d|%s|%s" rel (line-number-at-pos marqueur) regle message))
               (gtd-audit-buffer))))))

(defun gtd-audit-mcp-audit-fichier (chemin)
  "AuditFormel d'un fichier GTD : une Violation par ligne.

MCP Parameters:
  chemin - fichier GTD relatif à org-directory, par exemple MesProjets.txt"
  (mcp-gtd-commun-protege
    (mcp-gtd-commun-lignes
     (gtd-audit-mcp--violations (mcp-gtd-commun-fichier chemin))
     "Aucune violation detectee.")))

(defun gtd-audit-mcp-audit-tous ()
  "AuditFormel de tous les fichiers GTD (org-agenda-files), avec un total."
  (mcp-gtd-commun-protege
    (let ((lignes (cl-mapcan #'gtd-audit-mcp--violations (mcp-gtd-commun-fichiers-gtd))))
      (concat (mcp-gtd-commun-lignes lignes "Aucune violation detectee.")
              (format "\n\nTotal : %d violation(s)"
                      (cl-count-if-not (lambda (l) (string-prefix-p "CONFIG|" l)) lignes))))))

(defun gtd-audit-mcp-regles ()
  "Liste des identifiants de règles contrôlées par l'AuditFormel."
  (mcp-gtd-commun-protege
    (with-temp-buffer
      (insert-file-contents
       (replace-regexp-in-string "\\.elc\\'" ".el" (symbol-file 'gtd-audit--check 'defun)))
      (let (regles)
        (while (re-search-forward "\"\\(RULE-[A-Za-z%-]+\\)\"" nil t)
          (let ((r (match-string 1)))
            ;; "RULE-%s-…" : une règle par HeadingDelegation
            (dolist (x (if (string-match-p "%s" r)
                           (mapcar (lambda (k) (format r k)) gtd-modele-heading-delegation)
                         (list r)))
              (cl-pushnew x regles :test #'equal))))
        (string-join (sort regles #'string<) "\n")))))

(defun gtd-audit-mcp-enable ()
  "Active le serveur MCP gtd-audit."
  (mcp-gtd-commun-enregistrer
   gtd-audit-mcp-id
   :instructions "AuditFormel du système GTD : règles formelles et absolues (BasicRule). Une violation est une erreur de forme, jamais une question de sens. Format : fichier:ligne|RULE-…|explication."
   :tools
   (list (list #'gtd-audit-mcp-audit-fichier :id "audit_fichier" :read-only t
               :title "Auditer un fichier GTD"
               :description "Violations des règles formelles (RULE-…) d'un fichier GTD")
         (list #'gtd-audit-mcp-audit-tous :id "audit_tous" :read-only t
               :title "Auditer tout le système GTD"
               :description "Violations des règles formelles dans tous les fichiers GTD")
         (list #'gtd-audit-mcp-regles :id "regles" :read-only t
               :title "Règles contrôlées"
               :description "Identifiants des règles formelles contrôlées automatiquement"))))

(defun gtd-audit-mcp-disable ()
  "Désactive le serveur MCP gtd-audit."
  (mcp-gtd-commun-desenregistrer gtd-audit-mcp-id))

(provide 'gtd-audit-mcp)
;;; gtd-audit-mcp.el ends here
