;;; test-gtd-saisie-mcp.el --- Serveur MCP gtd-saisie (écriture) -*- lexical-binding: t; -*-
(require 'test-helper)

(ert-deftest gtd-saisie-mcp/capturer-todo-dans-l-inbox ()
  "Objectif : outil capturer, modèle t.
Attendu   : « ** TODO Appeler Bob » ajouté sous Inbox, après l'existant et avant « * Autre », avec l'heure ; buffer refermé.
Pourquoi  : même destination que la capture t."
  (with-mcp-gtd
    (should (string-match-p "TODO « Appeler Bob » ajouté sous Inbox"
                            (gtd-saisie-mcp-capturer "t" "Appeler Bob")))
    (let ((c (test-mcp-contenu "Tmp/AClasser.txt")))
      ;; sous Inbox, après l'existant, avant « * Autre »
      (should (string-match-p "\\* Inbox\n\\*\\* TODO Existant\n\\*\\* TODO Appeler Bob\n\\[[^]]+\\] capturé via MCP\n\\* Autre" c)))
    (should-not (find-buffer-visiting (expand-file-name "Tmp/AClasser.txt" org-directory)))))

(ert-deftest gtd-saisie-mcp/capturer-next-texte-nettoye ()
  "Objectif : outil capturer, modèle n, texte sale.
Attendu   : « ** NEXT Relancer le devis » sur une ligne.
Pourquoi  : un titre Org tient sur une ligne, sans étoiles en tête."
  (with-mcp-gtd
    (gtd-saisie-mcp-capturer "n" "** Relancer\nle devis  ")
    (should (string-match-p "^\\*\\* NEXT Relancer le devis$" (test-mcp-contenu "Tmp/AClasser.txt")))))

(ert-deftest gtd-saisie-mcp/capturer-refus ()
  "Objectif : captures refusées.
Attendu   : modèle j, texte vide, Inbox absente : erreur d'outil.
Pourquoi  : seuls t et n ; on n'écrit jamais n'importe où."
  (with-mcp-gtd
    (should-error (gtd-saisie-mcp-capturer "j" "x") :type 'mcp-server-lib-tool-error)
    (should-error (gtd-saisie-mcp-capturer "t" "  \n ") :type 'mcp-server-lib-tool-error)
    (with-temp-file org-default-travail-file (insert "* Pas d'inbox\n"))
    (should-error (gtd-saisie-mcp-capturer "t" "x") :type 'mcp-server-lib-tool-error)))

(ert-deftest gtd-saisie-mcp/cible-lue-dans-my-capture ()
  "Objectif : destination des captures MCP.
Attendu   : t → (AClasser.txt \"Inbox\" \"TODO\") ; n → NEXT.
Pourquoi  : la destination vient de my-capture.el, pas d'une copie."
  (with-mcp-gtd
    (should (equal (gtd-saisie-mcp--cible "t") (list org-default-travail-file "Inbox" "TODO")))
    (should (equal (nth 2 (gtd-saisie-mcp--cible "n")) "NEXT"))))

(ert-deftest gtd-saisie-mcp/trier-inbox-mail ()
  "Objectif : outil trier_inbox_mail.
Attendu   : réponse « * Output … OK » ; le mail devient « DELEGATED Sujet mail :@Bob: » et « Bonjour » disparaît.
Pourquoi  : même tri que fab/trie-inbox-mail."
  (with-mcp-gtd
    (let ((r (gtd-saisie-mcp-trier-inbox-mail)))
      (should (string-prefix-p "* Output" r))
      (should (string-match-p "OK" r)))
    (let ((c (test-mcp-contenu "Tmp/InboxMail.txt")))
      (should (string-match-p "^\\*\\* DELEGATED Sujet mail :@Bob:$" c))
      (should-not (string-match-p "^Bonjour" c)))))

(ert-deftest gtd-saisie-mcp/enregistrement-ecriture ()
  "Objectif : serveur gtd-saisie.
Attendu   : 2 outils, aucun en lecture seule.
Pourquoi  : c'est le serveur d'écriture, à activer à la demande."
  (gtd-saisie-mcp-enable)
  (unwind-protect
      (let ((outils (test-mcp-outils "gtd-saisie")))
        (should (equal (mapcar #'car outils) '("capturer" "trier_inbox_mail")))
        (should-not (cl-some (lambda (o) (plist-get (cdr o) :read-only)) outils)))
    (gtd-saisie-mcp-disable)))
