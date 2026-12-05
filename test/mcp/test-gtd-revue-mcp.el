;;; test-gtd-revue-mcp.el --- Serveur MCP gtd-revue (AuditIA) -*- lexical-binding: t; -*-
(require 'test-helper)

(ert-deftest gtd-revue-mcp/nom-weekly-courante ()
  (let ((n (gtd-revue-mcp-nom-weekly-courante)))
    (should (string-match-p "\\`WeeklyReview-[0-9]\\{4\\}-W[0-9]\\{2\\}\\.org\\'" n))
    (should (equal n (format-time-string "WeeklyReview-%G-W%V.org")))))

(ert-deftest gtd-revue-mcp/weekly-derniere-aucune ()
  (with-mcp-gtd
    (should (string-prefix-p "AUCUNE" (gtd-revue-mcp-weekly-derniere)))))

(ert-deftest gtd-revue-mcp/weekly-derniere ()
  (with-mcp-gtd
    (test-write-file gtd-revue-mcp-weekly-dir "WeeklyReview-2026-W48.org" "ancienne")
    (test-write-file gtd-revue-mcp-weekly-dir "WeeklyReview-2026-W49.org" "récente")
    (test-write-file gtd-revue-mcp-weekly-dir "notes.org" "ignorée")
    (should (equal "# WeeklyReview-2026-W49.org\n\nrécente" (gtd-revue-mcp-weekly-derniere)))))

(ert-deftest gtd-revue-mcp/weekly-par-semaine ()
  (with-mcp-gtd
    (test-write-file gtd-revue-mcp-weekly-dir "WeeklyReview-2026-W48.org" "W48")
    (should (equal "W48" (gtd-revue-mcp--weekly-semaine '(("semaine" . "2026-W48")))))
    (should-error (gtd-revue-mcp--weekly-semaine '(("semaine" . "../x"))) :type 'mcp-server-lib-tool-error)
    (should-error (gtd-revue-mcp--weekly-semaine '(("semaine" . "2026-W01"))) :type 'mcp-server-lib-tool-error)))

(ert-deftest gtd-revue-mcp/regles-du-depot ()
  (should (string-match-p "RULE-TODO-Planification" (gtd-revue-mcp--regle "ReglesAuditGTD-BasicRule.md")))
  (should (string-match-p "NON VERIFIABLE AVEC LES DONNEES FOURNIES" (gtd-revue-mcp--regle "ReglesAuditGTD-IA.md"))))

(ert-deftest gtd-revue-mcp/enregistrement ()
  (gtd-revue-mcp-enable)
  (unwind-protect
      (let* ((srv (gethash "gtd-revue" mcp-stub-serveurs))
             (uris (mapcar #'car (plist-get srv :resources))))
        (should (equal (mapcar #'car (test-mcp-outils "gtd-revue")) '("nom_weekly_courante" "weekly_derniere")))
        (should (equal uris '("gtd://regles/basic" "gtd://regles/ia" "gtd://weekly/derniere" "gtd://weekly/{semaine}")))
        (should (string-match-p "gtd://regles/ia" (plist-get srv :instructions)))
        ;; Les ressources statiques se lisent sans argument.
        (should (string-match-p "BasicRule\\|RULE-" (funcall (nth 1 (car (plist-get srv :resources)))))))
    (gtd-revue-mcp-disable)))
