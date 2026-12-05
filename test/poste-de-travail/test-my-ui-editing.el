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

;;;; Complétion : recherche approximative à la demande (~motif)

(ert-deftest my-editing/tilde-active-la-recherche-approximative ()
  (should (equal (my/orderless-flex-tilde "~mepr" 0 1) '(orderless-flex . "mepr")))
  (should (equal (my/orderless-flex-tilde "~mepr" 1 2) '(orderless-flex . "mepr"))))

(ert-deftest my-editing/sans-tilde-orderless-par-defaut ()
  (should-not (my/orderless-flex-tilde "mepr" 0 1))
  (should-not (my/orderless-flex-tilde "mes" 0 2))
  (should-not (my/orderless-flex-tilde "~" 0 1))     ; ~ seul : caractère ordinaire
  (should-not (my/orderless-flex-tilde "a~b" 0 1)))

(ert-deftest my-editing/dispatcher-ajoute-quand-orderless-se-charge ()
  (require 'orderless)                     ; bouchon test/stubs/orderless.el
  (should (memq #'my/orderless-flex-tilde orderless-style-dispatchers))
  ;; et une seule fois, même si la config est rechargée
  (add-to-list 'orderless-style-dispatchers #'my/orderless-flex-tilde)
  (should (= 1 (cl-count #'my/orderless-flex-tilde orderless-style-dispatchers))))

(ert-deftest my-editing/flex-trouve-mesprojets-avec-mepr ()
  "Le style flex (celui qu'applique orderless-flex) trouve MesProjets avec mepr."
  (let ((completion-ignore-case t)
        (completion-styles '(flex)))
    (should (member "MesProjets.txt"
                    (completion-all-completions "mepr" '("MesProjets.txt" "Journal.txt") nil 4)))))

