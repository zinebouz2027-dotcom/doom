;;; test-my-env.el --- my-log, my-env (profil d'environnement) -*- lexical-binding: t; -*-
(require 'test-helper)

;;;; my-log
(ert-deftest my-log/ecrit-dans-le-fichier ()
  (let ((my/init-log-file (make-temp-file "init-log-")))
    (mylog "bonjour %s" 42)
    (with-temp-buffer
      (insert-file-contents my/init-log-file)
      (should (string-match-p
               "^[0-9-]+ [0-9:]+ \\[INIT\\] bonjour 42$" (buffer-string))))))

(ert-deftest my-log/ajoute-sans-ecraser ()
  (let ((my/init-log-file (make-temp-file "init-log-")))
    (mylog "un") (mylog "deux")
    (with-temp-buffer
      (insert-file-contents my/init-log-file)
      (should (= 2 (count-lines (point-min) (point-max)))))))

;;;; my-env
(ert-deftest my-env/quatre-profils ()
  (should (= 4 (length my/env-profils)))
  (dolist (combo '((t t) (t nil) (nil t) (nil nil)))
    (should (= 5 (length (cdr (assoc combo my/env-profils)))))))

(ert-deftest my-env/profil-linux-perso ()
  (should (equal user-directory "~/Repos/"))
  (should (equal gtd-directory "~/Repos/Perso/"))
  (should (equal org-directory "~/Repos/Perso/RoamNotes/"))
  ;; Profil sans sous-dossiers : Tmp/Perso/Data = RoamNotes/
  (should (equal org-tmp-directory org-directory))
  (should (equal org-roam-db-location "~/org-roam-perso.db"))
  (should (equal org-id-locations-file "~/.orgids-perso")))

(ert-deftest my-env/abreviations-de-liens ()
  (dolist (k '("db" "img" "DbTravail" "DbPerso"))
    (should (assoc k org-link-abbrev-alist))))

(defun test-env-reload (my-env msystem)
  "Recharge my-env.el avec MY_ENV/MSYSTEM, puis rétablit le profil de test."
  (let ((old-env (getenv "MY_ENV")) (old-sys (getenv "MSYSTEM"))
        (find-file-hook find-file-hook) (doom-theme nil) res)
    (unwind-protect
        (progn
          (setenv "MY_ENV" my-env) (setenv "MSYSTEM" msystem)
          (load (expand-file-name "lisp/environnement/my-env" test-root) nil 'nomessage)
          (setq res (list :org org-directory :tmp org-tmp-directory
                          :theme doom-theme
                          :ro (memq 'my-read-only find-file-hook))))
      (setenv "MY_ENV" old-env) (setenv "MSYSTEM" old-sys)
      (load (expand-file-name "lisp/environnement/my-env" test-root) nil 'nomessage))
    res))

(ert-deftest my-env/profil-windows-travail ()
  (let ((r (test-env-reload nil "MINGW64")))
    (should (equal (plist-get r :org) "~/OneDrive - Diagnostica Stago/GTD/RoamNotes/"))
    (should (equal (plist-get r :tmp) "~/OneDrive - Diagnostica Stago/GTD/RoamNotes/Tmp/"))))

(ert-deftest my-env/profil-white-theme-clair ()
  (let ((r (test-env-reload "WHITE" nil)))
    (should (eq (plist-get r :theme) 'doom-one-light))
    (should-not (plist-get r :ro))
    (should (equal (plist-get r :org) "~/Repos/Travail/RoamNotes/"))))

(ert-deftest my-env/profil-ro-lecture-seule ()
  (let ((r (test-env-reload "RO" nil)))
    (should (eq (plist-get r :theme) 'doom-one-light))
    (should (plist-get r :ro))))
