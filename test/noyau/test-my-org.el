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
