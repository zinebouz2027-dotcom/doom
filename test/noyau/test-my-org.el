;;; test-my-org.el --- my-org (réglages Org de base) -*- lexical-binding: t; -*-
(require 'test-helper)

;;;; my-org
(ert-deftest my-org/reglages ()
  "Objectif : réglages Org de base.
Attendu   : priorité par défaut D, historique dans un tiroir, ouverture en mode contenu, .txt ouverts en Org.
Pourquoi  : D = non priorisé ; les fichiers GTD sont des .txt."
  (should (eq org-default-priority ?D))
  (should org-log-into-drawer)
  (should (eq org-startup-folded 'content))
  (should (eq 'org-mode (assoc-default "x.txt" auto-mode-alist #'string-match))))

(ert-deftest gtd-modele/todo-keywords-coherents ()
  "Objectif : cohérence de la séquence #+TODO: du noyau.
Attendu   : tous les TodoKeyword des groupes sont avant « | » ; « | DONE » termine la séquence.
Pourquoi  : un groupe qui citerait un mot-clé absent de la séquence serait incohérent."
  (dolist (k (append gtd-modele-heading-action gtd-modele-heading-suivi gtd-modele-heading-structure
                     '("TODO" "TOREVIEW")))
    (should (member k (cl-subseq gtd-modele-todo-keywords 0 (cl-position "|" gtd-modele-todo-keywords :test #'equal)))))
  (should (equal (last gtd-modele-todo-keywords 2) '("|" "DONE"))))

(ert-deftest gtd-modele/ordre-de-reference ()
  "Objectif : ordre de la séquence du noyau.
Attendu   : il est identique à la ligne #+TODO: de référence.
Pourquoi  : décision du 2026-12-06 : la ligne de l'utilisatrice fait foi."
  (should (equal (concat "#+TODO: " (string-join gtd-modele-todo-keywords " ") "\n")
                 test-mcp-todo))
  (should (equal (string-join gtd-modele-todo-keywords " ")
                 "AREA PROJET OBJECTIF NEXT TODO WAITING DELEGATED TODELEGATE SOMEDAY HABIT TOREVIEW | DONE")))
