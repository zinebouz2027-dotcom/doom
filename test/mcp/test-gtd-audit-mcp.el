;;; test-gtd-audit-mcp.el --- Serveur MCP gtd-audit (AuditFormel) -*- lexical-binding: t; -*-
(require 'test-helper)

(ert-deftest gtd-audit-mcp/audit-fichier ()
  (with-mcp-gtd
    (let ((r (gtd-audit-mcp-audit-fichier "MesProjets.txt")))
      (should (string-match-p "^MesProjets\\.txt:[0-9]+|RULE-TAG-TagDeclareDansListe|Tag non declare : inconnu$" r))
      (should (string-match-p "|RULE-HABIT-ProjetPasUniquementHabit|" r))
      ;; Le Projet actif est conforme : aucune violation à sa ligne (2).
      (should-not (string-match-p "^MesProjets\\.txt:2|" r)))))

(ert-deftest gtd-audit-mcp/exclusion-toreview ()
  (with-mcp-gtd
    ;; « NEXT Secret » (sans date future… et sous TOREVIEW) ne doit rien produire.
    (let* ((r (gtd-audit-mcp-audit-fichier "MesProjets.txt"))
           (ligne (with-temp-buffer
                    (insert (test-mcp-contenu "MesProjets.txt"))
                    (goto-char (point-min)) (search-forward "Secret")
                    (line-number-at-pos))))
      (should-not (string-match-p (format "^MesProjets\\.txt:%d|" ligne) r)))))

(ert-deftest gtd-audit-mcp/fichier-conforme ()
  (with-mcp-gtd
    (should (equal "Aucune violation detectee." (gtd-audit-mcp-audit-fichier "Tmp/AClasser.txt")))))

(ert-deftest gtd-audit-mcp/hors-perimetre ()
  (with-mcp-gtd
    (should-error (gtd-audit-mcp-audit-fichier "/etc/hosts") :type 'mcp-server-lib-tool-error)))

(ert-deftest gtd-audit-mcp/erreur-configuration-csv ()
  (with-mcp-gtd
    (delete-file (expand-file-name "allTag.csv" org-directory))
    (gtd-audit-load-tags)
    (let ((r (gtd-audit-mcp-audit-fichier "MesProjets.txt")))
      (should (string-prefix-p "CONFIG|CSV|" r))
      (should-not (string-match-p "RULE-TAG-" r)))))

(ert-deftest gtd-audit-mcp/audit-tous ()
  (with-mcp-gtd
    (let ((r (gtd-audit-mcp-audit-tous)))
      (should (string-match-p "Total : [1-9][0-9]* violation(s)\\'" r))
      (should (string-match-p "^MesProjets\\.txt:" r)))))

(ert-deftest gtd-audit-mcp/regles ()
  (let ((r (split-string (gtd-audit-mcp-regles) "\n")))
    (dolist (x '("RULE-TODO-Planification" "RULE-TOREVIEW-Format"
                 "RULE-WAITING-TagActeurUnique" "RULE-DELEGATED-PlanificationObligatoire"))
      (should (member x r)))
    (should-not (cl-some (lambda (x) (string-match-p "%" x)) r))))

(ert-deftest gtd-audit-mcp/enregistrement ()
  (gtd-audit-mcp-enable)
  (unwind-protect
      (let ((outils (test-mcp-outils "gtd-audit")))
        (should (equal (mapcar #'car outils) '("audit_fichier" "audit_tous" "regles")))
        (should (cl-every (lambda (o) (plist-get (cdr o) :read-only)) outils)))
    (gtd-audit-mcp-disable))
  (should-not (mcp-server-lib-server-registered-p "gtd-audit")))
