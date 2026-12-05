;;; test-my-org.el --- my-org (réglages Org de base) -*- lexical-binding: t; -*-
(require 'test-helper)

;;;; my-org
(ert-deftest my-org/reglages ()
  (should (eq org-default-priority ?D))
  (should org-log-into-drawer)
  (should (eq org-startup-folded 'content))
  (should (eq 'org-mode (assoc-default "x.txt" auto-mode-alist #'string-match))))
