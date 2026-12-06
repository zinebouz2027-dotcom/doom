;;; test-noyau-exemples.el --- Noyau partagé : spécification par l'exemple -*- lexical-binding: t; -*-
;; Le noyau est décrit dans test/noyau/exemples/modele.org.
(require 'test-helper)

(defconst test-noyau-modele (expand-file-name "modele.org" (test-exemple-dir "noyau")))

(ert-deftest noyau-exemples/ligne-todo ()
  "Objectif : ligne #+TODO: de référence (tableau « todo »).
Attendu   : gtd-modele-todo-keywords suit exactement cette ligne.
Pourquoi  : c'est l'ordre choisi pour les fichiers GTD ; il fixe le cycle de C-c C-t."
  (let ((ligne (car (car (test-exemple-table test-noyau-modele "todo")))))
    (should (equal (replace-regexp-in-string "\\\\vert" "|" ligne)
                   (string-join gtd-modele-todo-keywords " ")))))

(ert-deftest noyau-exemples/groupes ()
  "Objectif : groupes de TodoKeyword du langage omniprésent (tableau « groupes »).
Attendu   : chaque variable contient exactement ces TodoKeyword, dans cet ordre.
Pourquoi  : l'audit, l'agenda et la couche MCP partagent ces définitions."
  (dolist (l (test-exemple-table test-noyau-modele "groupes"))
    (ert-info ((format "%S" l))
      (should (equal (split-string (nth 2 l)) (symbol-value (intern (nth 1 l))))))))

(ert-deftest noyau-exemples/reglages ()
  "Objectif : réglages Org de base (tableau « reglages »).
Attendu   : chaque variable a la valeur du tableau.
Pourquoi  : voir la colonne « pourquoi »."
  (test-exemple-verifier-reglages test-noyau-modele "reglages"))
