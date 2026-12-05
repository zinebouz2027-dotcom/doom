;;; test-mcp-gtd.el --- Catalogue des serveurs MCP -*- lexical-binding: t; -*-
(require 'test-helper)

(ert-deftest mcp-gtd/catalogue-complet ()
  (should (equal (mapcar #'car mcp-gtd-serveurs)
                 '("gtd-audit" "gtd-pilotage" "gtd-revue" "gtd-tags" "gtd-saisie")))
  (dolist (s mcp-gtd-serveurs)
    (should (fboundp (nth 1 s)))
    (should (fboundp (nth 2 s)))
    (should (memq (nth 3 s) '(lecture ecriture)))))

(ert-deftest mcp-gtd/un-seul-serveur-d-ecriture ()
  (should (equal '("gtd-saisie")
                 (mapcar #'car (cl-remove-if-not (lambda (s) (eq (nth 3 s) 'ecriture))
                                                 mcp-gtd-serveurs)))))

(ert-deftest mcp-gtd/commande-claude ()
  (let ((mcp-server-lib-install-directory "/opt/emacs d/"))
    (should (equal (mcp-gtd-commande-claude "gtd-tags")
                   (concat "claude mcp add -s user -t stdio gtd-tags -- "
                           (shell-quote-argument "/opt/emacs d/emacs-mcp-stdio.sh")
                           " --server-id=gtd-tags --init-function=gtd-tags-mcp-enable"
                           " --stop-function=gtd-tags-mcp-disable")))
    (should-error (mcp-gtd-commande-claude "inconnu") :type 'user-error)))

(ert-deftest mcp-gtd/commandes-sans-puis-avec-ecriture ()
  (let ((lecture (mcp-gtd-commandes-claude))
        (tout (mcp-gtd-commandes-claude t)))
    (should (= 4 (cl-count-if (lambda (l) (string-prefix-p "claude mcp add" l))
                              (split-string lecture "\n"))))
    (should-not (string-match-p "gtd-saisie" lecture))
    (should (string-match-p "--server-id=gtd-saisie" tout))))

(ert-deftest mcp-gtd/activer-et-desactiver-tous ()
  (mcp-gtd-activer-tous)
  (unwind-protect
      (progn
        (dolist (id '("gtd-audit" "gtd-pilotage" "gtd-revue" "gtd-tags"))
          (should (mcp-server-lib-server-registered-p id)))
        (should-not (mcp-server-lib-server-registered-p "gtd-saisie"))
        (should (string-match-p "gtd-tags +lecture +enregistré" (mcp-gtd-etat)))
        (mcp-gtd-activer-tous t)
        (should (mcp-server-lib-server-registered-p "gtd-saisie")))
    (mcp-gtd-desactiver-tous))
  (dolist (s mcp-gtd-serveurs)
    (should-not (mcp-server-lib-server-registered-p (car s)))))
