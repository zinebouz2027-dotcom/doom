;;; test-connaissance-exemples.el --- Connaissance : spécification par l'exemple -*- lexical-binding: t; -*-
;; Les réglages Org-roam sont décrits dans test/connaissance/exemples/reglages.org.
(require 'test-helper)

(ert-deftest connaissance-exemples/reglages ()
  "Objectif : réglages Org-roam (tableau « reglages »).
Attendu   : chaque variable a la valeur du tableau.
Pourquoi  : notes et fichiers GTD forment une seule base de connaissance (colonne « pourquoi »)."
  (test-exemple-verifier-reglages
   (expand-file-name "reglages.org" (test-exemple-dir "connaissance")) "reglages"))
