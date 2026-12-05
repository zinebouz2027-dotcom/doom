;;; integration-mcp.el --- Couche MCP avec la VRAIE mcp-server-lib -*- lexical-binding: t; -*-
;; Lancé par test/runTest.sh seulement si MCP_SERVER_LIB_DIR est défini :
;;   MCP_SERVER_LIB_DIR=~/src/mcp-server-lib.el bash test/runTest.sh
;; Vérifie le protocole de bout en bout (JSON-RPC) : schémas d'entrée déduits
;; des docstrings « MCP Parameters: », appels d'outils, lecture de ressources.

(require 'test-helper)
(require 'json)

(defun integ-requete (requete serveur)
  (mcp-server-lib-process-jsonrpc-parsed requete serveur))

(defun integ-texte (reponse)
  "Texte du premier contenu d'une réponse tools/call."
  (let-alist reponse (alist-get 'text (aref .result.content 0))))

(defmacro integ-avec-serveur (enable disable &rest body)
  (declare (indent 2))
  `(progn
     (mcp-server-lib-start)
     (,enable)
     (unwind-protect (progn ,@body)
       (,disable)
       (mcp-server-lib-stop))))

(ert-deftest integ-mcp/bibliotheque-reelle ()
  (should (fboundp 'mcp-server-lib-process-jsonrpc-parsed))
  (should-not (boundp 'mcp-stub-serveurs)))

(ert-deftest integ-mcp/audit-liste-et-appel ()
  (with-mcp-gtd
    (integ-avec-serveur gtd-audit-mcp-enable gtd-audit-mcp-disable
      (let* ((liste (integ-requete (mcp-server-lib-create-tools-list-request) "gtd-audit"))
             (outils (let-alist liste (append .result.tools nil)))
             (audit (cl-find "audit_fichier" outils :key (lambda (o) (alist-get 'name o)) :test #'equal)))
        (should (= 3 (length outils)))
        (should audit)
        (should (assq 'chemin (let-alist audit .inputSchema.properties)))
        (should (eq t (let-alist audit .annotations.readOnlyHint))))
      (should (string-match-p
               "RULE-TAG-TagDeclareDansListe"
               (integ-texte (integ-requete (mcp-server-lib-create-tools-call-request
                                            "audit_fichier" 2 '(("chemin" . "MesProjets.txt")))
                                           "gtd-audit")))))))

(ert-deftest integ-mcp/erreur-d-outil-renvoyee-au-client ()
  (with-mcp-gtd
    (integ-avec-serveur gtd-audit-mcp-enable gtd-audit-mcp-disable
      (let ((r (integ-requete (mcp-server-lib-create-tools-call-request
                               "audit_fichier" 3 '(("chemin" . "/etc/hosts")))
                              "gtd-audit")))
        (should (let-alist r (or .error (eq t .result.isError))))))))

(ert-deftest integ-mcp/pilotage-acteur ()
  (with-mcp-gtd
    (integ-avec-serveur gtd-pilotage-mcp-enable gtd-pilotage-mcp-disable
      (let ((txt (integ-texte (integ-requete (mcp-server-lib-create-tools-call-request
                                              "actions_par_acteur" 4 '(("tag_acteur" . "@Bob")))
                                             "gtd-pilotage"))))
        (should (string-match-p "Faire relire|TagActeur" txt))
        (should-not (string-match-p "Secret" txt))))))

(ert-deftest integ-mcp/revue-ressources ()
  (integ-avec-serveur gtd-revue-mcp-enable gtd-revue-mcp-disable
    (let* ((r (integ-requete (mcp-server-lib-create-resources-read-request "gtd://regles/basic")
                             "gtd-revue"))
           (txt (let-alist r (alist-get 'text (aref .result.contents 0)))))
      (should (string-match-p "RULE-TODO-Planification" txt)))))

(ert-deftest integ-mcp/saisie-deux-parametres ()
  (with-mcp-gtd
    (integ-avec-serveur gtd-saisie-mcp-enable gtd-saisie-mcp-disable
      (integ-requete (mcp-server-lib-create-tools-call-request
                      "capturer" 5 '(("modele" . "n") ("texte" . "Via JSON-RPC")))
                     "gtd-saisie")
      (should (string-match-p "^\\*\\* NEXT Via JSON-RPC$" (test-mcp-contenu "Tmp/AClasser.txt"))))))

(ert-deftest integ-mcp/tags-perso-pro ()
  (with-espaces-perso-pro
    (integ-avec-serveur gtd-tags-mcp-enable gtd-tags-mcp-disable
      (let ((txt (integ-texte (integ-requete (mcp-server-lib-create-tools-call-request
                                              "rechercher_tag" 6 '(("tag" . "@Bob") ("espace" . "tous")))
                                             "gtd-tags"))))
        (should (string-match-p "^perso|NEXT|Appeler Bob" txt))
        (should (string-match-p "^pro|DELEGATED|Tests de charge" txt))))))
