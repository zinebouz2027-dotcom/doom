;;; test-my-org.el --- my-org (réglages Org de base) -*- lexical-binding: t; -*-
(require 'test-helper)

;;;; my-org
(ert-deftest my-org/reglages ()
  (should (eq org-default-priority ?D))
  (should org-log-into-drawer)
  (should (eq org-startup-folded 'content))
  (should (eq 'org-mode (assoc-default "x.txt" auto-mode-alist #'string-match))))

(ert-deftest gtd-modele/todo-keywords-coherents ()
  "La séquence #+TODO: du noyau contient tous les groupes, DONE après « | »."
  (dolist (k (append gtd-modele-heading-action gtd-modele-heading-suivi gtd-modele-heading-structure
                     '("TODO" "TOREVIEW")))
    (should (member k (cl-subseq gtd-modele-todo-keywords 0 (cl-position "|" gtd-modele-todo-keywords :test #'equal)))))
  (should (equal (last gtd-modele-todo-keywords 2) '("|" "DONE"))))

(ert-deftest gtd-modele/ordre-de-reference ()
  "La séquence du noyau suit la ligne #+TODO: de référence de l'utilisateur."
  (should (equal (concat "#+TODO: " (string-join gtd-modele-todo-keywords " ") "\n")
                 test-mcp-todo))
  (should (equal (string-join gtd-modele-todo-keywords " ")
                 "AREA PROJET OBJECTIF NEXT TODO WAITING DELEGATED TODELEGATE SOMEDAY HABIT TOREVIEW | DONE")))
