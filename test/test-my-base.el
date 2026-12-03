;;; test-my-base.el --- my-log, my-env, my-ui, my-editing, my-org, my-roam -*- lexical-binding: t; -*-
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
          (load (expand-file-name "lisp/my-env" test-root) nil 'nomessage)
          (setq res (list :org org-directory :tmp org-tmp-directory
                          :theme doom-theme
                          :ro (memq 'my-read-only find-file-hook))))
      (setenv "MY_ENV" old-env) (setenv "MSYSTEM" old-sys)
      (load (expand-file-name "lisp/my-env" test-root) nil 'nomessage))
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

;;;; my-ui
(ert-deftest my-ui/reglages ()
  (should (equal (format "%s" (font-get doom-font :family)) "monospace"))
  (should (eq 20 (font-get doom-font :size)))
  (should (null display-line-numbers-type))
  (should (memq 'toggle-frame-maximized window-setup-hook)))

;;;; my-editing
(ert-deftest my-editing/reglages ()
  (should completion-ignore-case)
  (should (equal completion-styles '(flex)))
  (should (eq enable-local-variables :all))
  (should global-auto-revert-mode)
  (should kill-whole-line))

(ert-deftest my-editing/final-newline-global ()
  "BUG connu : `require-final-newline' devient buffer-local quand on le setq ;
le (setq require-final-newline t) de my-editing.el ne touche donc que le
buffer où la config est chargée. Correction : setq-default."
  :expected-result :failed
  (should (eq t (default-value 'require-final-newline))))

(ert-deftest my-editing/apostrophe-est-ponctuation ()
  (with-temp-buffer
    (text-mode)
    (should (eq ?. (char-syntax ?'))))
  (with-temp-buffer
    (emacs-lisp-mode)
    (should (eq ?. (char-syntax ?')))))

;;;; my-org
(ert-deftest my-org/reglages ()
  (should (eq org-default-priority ?D))
  (should org-log-into-drawer)
  (should (eq org-startup-folded 'content))
  (should (eq 'org-mode (assoc-default "x.txt" auto-mode-alist #'string-match))))

;;;; my-roam
(ert-deftest my-roam/reglages ()
  (should (equal org-roam-file-extensions '("org" "txt")))
  (should org-roam-completion-everywhere)
  (should org-id-link-to-org-use-id))
