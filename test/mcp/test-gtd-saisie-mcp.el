;;; test-gtd-saisie-mcp.el --- Serveur MCP gtd-saisie (écriture) -*- lexical-binding: t; -*-
(require 'test-helper)

(ert-deftest gtd-saisie-mcp/capturer-todo-dans-l-inbox ()
  (with-mcp-gtd
    (should (string-match-p "TODO « Appeler Bob » ajouté sous Inbox"
                            (gtd-saisie-mcp-capturer "t" "Appeler Bob")))
    (let ((c (test-mcp-contenu "Tmp/AClasser.txt")))
      ;; sous Inbox, après l'existant, avant « * Autre »
      (should (string-match-p "\\* Inbox\n\\*\\* TODO Existant\n\\*\\* TODO Appeler Bob\n\\[[^]]+\\] capturé via MCP\n\\* Autre" c)))
    (should-not (find-buffer-visiting (expand-file-name "Tmp/AClasser.txt" org-directory)))))

(ert-deftest gtd-saisie-mcp/capturer-next-texte-nettoye ()
  (with-mcp-gtd
    (gtd-saisie-mcp-capturer "n" "** Relancer\nle devis  ")
    (should (string-match-p "^\\*\\* NEXT Relancer le devis$" (test-mcp-contenu "Tmp/AClasser.txt")))))

(ert-deftest gtd-saisie-mcp/capturer-refus ()
  (with-mcp-gtd
    (should-error (gtd-saisie-mcp-capturer "j" "x") :type 'mcp-server-lib-tool-error)
    (should-error (gtd-saisie-mcp-capturer "t" "  \n ") :type 'mcp-server-lib-tool-error)
    (with-temp-file org-default-travail-file (insert "* Pas d'inbox\n"))
    (should-error (gtd-saisie-mcp-capturer "t" "x") :type 'mcp-server-lib-tool-error)))

(ert-deftest gtd-saisie-mcp/cible-lue-dans-my-capture ()
  (with-mcp-gtd
    (should (equal (gtd-saisie-mcp--cible "t") (list org-default-travail-file "Inbox" "TODO")))
    (should (equal (nth 2 (gtd-saisie-mcp--cible "n")) "NEXT"))))

(ert-deftest gtd-saisie-mcp/trier-inbox-mail ()
  (with-mcp-gtd
    (let ((r (gtd-saisie-mcp-trier-inbox-mail)))
      (should (string-prefix-p "* Output" r))
      (should (string-match-p "OK" r)))
    (let ((c (test-mcp-contenu "Tmp/InboxMail.txt")))
      (should (string-match-p "^\\*\\* DELEGATED Sujet mail :@Bob:$" c))
      (should-not (string-match-p "^Bonjour" c)))))

(ert-deftest gtd-saisie-mcp/enregistrement-ecriture ()
  (gtd-saisie-mcp-enable)
  (unwind-protect
      (let ((outils (test-mcp-outils "gtd-saisie")))
        (should (equal (mapcar #'car outils) '("capturer" "trier_inbox_mail")))
        (should-not (cl-some (lambda (o) (plist-get (cdr o) :read-only)) outils)))
    (gtd-saisie-mcp-disable)))
