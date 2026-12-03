;;; dogears.el --- Bouchon de test -*- lexical-binding: t; -*-
(defvar dogears-ignore-modes nil)
(defvar dogears-functions nil)
(defvar dogears-hooks nil)
(defvar dogears-limit nil)
(defvar dogears-line-width nil)
(defvar dogears-idle nil)
(defvar dogears-mode nil)
(defun dogears-mode (&optional arg) (setq dogears-mode (not (eq arg -1))))
(dolist (f '(dogears-go dogears-back dogears-forward dogears-list
             dogears-remember dogears-sidebar))
  (defalias f #'ignore))
(provide 'dogears)
