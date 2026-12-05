;;; test-my-ui-editing.el --- my-ui, my-editing (poste de travail) -*- lexical-binding: t; -*-
(require 'test-helper)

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
  "`require-final-newline' devient buffer-local au setq : il faut setq-default."
  (should (eq t (default-value 'require-final-newline))))

(ert-deftest my-editing/apostrophe-est-ponctuation ()
  (with-temp-buffer
    (text-mode)
    (should (eq ?. (char-syntax ?'))))
  (with-temp-buffer
    (emacs-lisp-mode)
    (should (eq ?. (char-syntax ?')))))
