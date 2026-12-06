;;; test-my-org-late.el -*- lexical-binding: t; -*-
(require 'test-helper)

(ert-deftest my-org-late/fichiers-par-defaut ()
  (should (equal org-default-notes-file (concat org-tmp-directory "InboxMail.txt")))
  (should (equal org-default-travail-file (concat org-tmp-directory "AClasser.txt")))
  (should (equal org-default-point-file (concat org-tmp-directory "journal.txt"))))

(ert-deftest my-org-late/roam-et-drill ()
  (should (equal org-roam-directory org-directory))
  (should (equal org-roam-node-display-template "${doom-hierarchy:*}"))
  (should (eq org-drill-scope 'directory)))

(ert-deftest my-org-late/archive-par-fichier-source ()
  (should (equal org-archive-location (concat gtd-directory "Archive/%s_archive.txt::")))
  ;; même valeur à chaque chargement (plus d'horodatage par session)
  (should-not (string-match-p "[0-9]\\{14\\}" org-archive-location)))

(ert-deftest my-org-late/drill-suit-le-profil ()
  (should (equal org-drill-directory org-directory)))

(ert-deftest my-org-late/messages-reactives ()
  (let ((message-log-max nil))
    (test-load-module "environnement/my-org-late")
    (should (eql message-log-max 1000))))

(ert-deftest my-org-late/agenda-files-uniquement-txt ()
  (let ((dir (file-name-as-directory (make-temp-file "roam-" t))))
    (test-write-file dir "a.txt" "* A\n")
    (test-write-file dir "sous/b.txt" "* B\n")
    (test-write-file dir "c.org" "* C\n")
    (let ((org-directory dir) org-agenda-files)
      (load (expand-file-name "lisp/environnement/my-org-late" test-root) nil 'nomessage)
      (should (equal (sort (mapcar #'file-name-nondirectory org-agenda-files) #'string<)
                     '("a.txt" "b.txt"))))
    (load (expand-file-name "lisp/environnement/my-org-late" test-root) nil 'nomessage)))
