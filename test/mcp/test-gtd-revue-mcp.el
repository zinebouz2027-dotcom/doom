;;; test-gtd-revue-mcp.el --- Serveur MCP gtd-revue (AuditIA) -*- lexical-binding: t; -*-
(require 'test-helper)

(ert-deftest gtd-revue-mcp/nom-weekly-courante ()
  "Objectif : outil nom_weekly_courante.
Attendu   : « WeeklyReview-AAAA-Www.org » de la semaine ISO courante.
Pourquoi  : nom imposé par le référentiel de l'AuditIA."
  (let ((n (gtd-revue-mcp-nom-weekly-courante)))
    (should (string-match-p "\\`WeeklyReview-[0-9]\\{4\\}-W[0-9]\\{2\\}\\.org\\'" n))
    (should (equal n (format-time-string "WeeklyReview-%G-W%V.org")))))

(ert-deftest gtd-revue-mcp/weekly-derniere-aucune ()
  "Objectif : aucune weekly archivée.
Attendu   : réponse commençant par « AUCUNE ».
Pourquoi  : l'agent doit demander s'il s'agit de la première weekly."
  (with-mcp-gtd
    (should (string-prefix-p "AUCUNE" (gtd-revue-mcp-weekly-derniere)))))

(ert-deftest gtd-revue-mcp/weekly-derniere ()
  "Objectif : plusieurs weeklies archivées.
Attendu   : la plus récente (W49) avec son nom ; le fichier qui n'est pas une weekly est ignoré.
Pourquoi  : la dernière weekly fait foi."
  (with-mcp-gtd
    (test-write-file gtd-revue-mcp-weekly-dir "WeeklyReview-2026-W48.org" "ancienne")
    (test-write-file gtd-revue-mcp-weekly-dir "WeeklyReview-2026-W49.org" "récente")
    (test-write-file gtd-revue-mcp-weekly-dir "notes.org" "ignorée")
    (should (equal "# WeeklyReview-2026-W49.org\n\nrécente" (gtd-revue-mcp-weekly-derniere)))))

(ert-deftest gtd-revue-mcp/weekly-par-semaine ()
  "Objectif : ressource gtd://weekly/{semaine}.
Attendu   : 2026-W48 est lue ; « ../x » et une semaine absente sont refusées.
Pourquoi  : le paramètre ne peut pas servir à sortir du dossier."
  (with-mcp-gtd
    (test-write-file gtd-revue-mcp-weekly-dir "WeeklyReview-2026-W48.org" "W48")
    (should (equal "W48" (gtd-revue-mcp--weekly-semaine '(("semaine" . "2026-W48")))))
    (should-error (gtd-revue-mcp--weekly-semaine '(("semaine" . "../x"))) :type 'mcp-server-lib-tool-error)
    (should-error (gtd-revue-mcp--weekly-semaine '(("semaine" . "2026-W01"))) :type 'mcp-server-lib-tool-error)))

(ert-deftest gtd-revue-mcp/regles-du-depot ()
  "Objectif : ressources des référentiels.
Attendu   : BasicRule contient RULE-TODO-Planification ; le référentiel IA contient « NON VERIFIABLE AVEC LES DONNEES FOURNIES ».
Pourquoi  : les ressources lisent les fichiers de docs/ddd/references/."
  (should (string-match-p "RULE-TODO-Planification" (gtd-revue-mcp--regle "ReglesAuditGTD-BasicRule.md")))
  (should (string-match-p "NON VERIFIABLE AVEC LES DONNEES FOURNIES" (gtd-revue-mcp--regle "ReglesAuditGTD-IA.md"))))

(ert-deftest gtd-revue-mcp/enregistrement ()
  "Objectif : serveur gtd-revue.
Attendu   : 2 outils, 4 ressources, des instructions qui citent gtd://regles/ia ; la ressource BasicRule se lit sans paramètre.
Pourquoi  : l'agent reçoit son référentiel et sa mémoire."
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
