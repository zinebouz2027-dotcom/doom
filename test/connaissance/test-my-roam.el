;;; test-my-roam.el --- my-roam (Org-roam) -*- lexical-binding: t; -*-
(require 'test-helper)

;;;; my-roam
(ert-deftest my-roam/reglages ()
  (should (equal org-roam-file-extensions '("org" "txt")))
  (should org-roam-completion-everywhere)
  (should org-id-link-to-org-use-id))
