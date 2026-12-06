;;; test-my-roam.el --- my-roam (Org-roam) -*- lexical-binding: t; -*-
(require 'test-helper)

;;;; my-roam
(ert-deftest my-roam/reglages ()
  "Objectif : réglages Org-roam.
Attendu   : extensions org et txt ; complétion partout ; liens par identifiant.
Pourquoi  : les fichiers GTD (.txt) font partie de la base Org-roam."
  (should (equal org-roam-file-extensions '("org" "txt")))
  (should org-roam-completion-everywhere)
  (should org-id-link-to-org-use-id))
