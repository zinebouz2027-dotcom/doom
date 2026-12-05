;;; test-mcp-gtd-commun.el --- Couche MCP : garde-fous communs -*- lexical-binding: t; -*-
(require 'test-helper)

(ert-deftest mcp-commun/fichier-dans-le-perimetre ()
  (with-mcp-gtd
    (should (equal (mcp-gtd-commun-fichier "MesProjets.txt")
                   (expand-file-name "MesProjets.txt" org-directory)))
    (should (equal (mcp-gtd-commun-relatif (mcp-gtd-commun-fichier "Tmp/AClasser.txt"))
                   "Tmp/AClasser.txt"))))

(ert-deftest mcp-commun/fichier-hors-perimetre-refuse ()
  (with-mcp-gtd
    (should-error (mcp-gtd-commun-fichier "../../etc/passwd") :type 'mcp-server-lib-tool-error)
    (should-error (mcp-gtd-commun-fichier "/etc/hosts") :type 'mcp-server-lib-tool-error)
    (should-error (mcp-gtd-commun-fichier "absent.txt") :type 'mcp-server-lib-tool-error)
    (should-error (mcp-gtd-commun-fichier "  ") :type 'mcp-server-lib-tool-error)))

(ert-deftest mcp-commun/fichiers-gtd-limites-a-org-directory ()
  (with-mcp-gtd
    (let ((org-agenda-files (cons "/etc/hosts" org-agenda-files)))
      (should (= 2 (length (mcp-gtd-commun-fichiers-gtd))))
      (should-not (member "/etc/hosts" (mcp-gtd-commun-fichiers-gtd))))))

(ert-deftest mcp-commun/exclusion-toreview ()
  (with-org-buffer "* TOREVIEW [2026-12-01]R\n** NEXT Dessous\n*** NEXT Plus bas\n* NEXT Ailleurs\n"
    (test-goto-heading "Dessous") (should (mcp-gtd-commun-sous-toreview-p))
    (test-goto-heading "Plus bas") (should (mcp-gtd-commun-sous-toreview-p))
    (test-goto-heading "TOREVIEW") (should-not (mcp-gtd-commun-sous-toreview-p))
    (test-goto-heading "Ailleurs") (should-not (mcp-gtd-commun-sous-toreview-p))))

(ert-deftest mcp-commun/buffer-referme-seulement-s-il-etait-ferme ()
  (with-mcp-gtd
    (let ((f (mcp-gtd-commun-fichier "MesProjets.txt")))
      (should-not (find-buffer-visiting f))
      (should (eq 'org-mode (mcp-gtd-commun-avec-fichier f major-mode)))
      (should-not (find-buffer-visiting f))
      (let ((b (find-file-noselect f)))
        (unwind-protect
            (progn (mcp-gtd-commun-avec-fichier f t)
                   (should (buffer-live-p b)))
          (kill-buffer b))))))

(ert-deftest mcp-commun/erreurs-converties-en-erreur-d-outil ()
  (should-error (mcp-gtd-commun-protege (error "boum")) :type 'mcp-server-lib-tool-error)
  (should-error (mcp-gtd-commun-protege (mcp-gtd-commun-erreur "x %d" 1))
                :type 'mcp-server-lib-tool-error)
  (should (equal "ok" (mcp-gtd-commun-protege "ok"))))

(ert-deftest mcp-commun/lignes ()
  (should (equal "a\nb" (mcp-gtd-commun-lignes '("a" "b"))))
  (should (equal "rien" (mcp-gtd-commun-lignes nil "rien"))))

(ert-deftest mcp-commun/enregistrement ()
  (mcp-gtd-commun-enregistrer "test-srv" :tools nil)
  (should (mcp-server-lib-server-registered-p "test-srv"))
  (should (equal "test-srv" (plist-get (gethash "test-srv" mcp-stub-serveurs) :name)))
  (mcp-gtd-commun-desenregistrer "test-srv")
  (should-not (mcp-server-lib-server-registered-p "test-srv")))
