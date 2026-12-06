;;; test-my-ui-editing.el --- my-ui, my-editing (poste de travail) -*- lexical-binding: t; -*-
(require 'test-helper)

;;;; my-ui
(ert-deftest my-ui/reglages ()
  "Objectif : police, numéros de ligne, fenêtre.
Attendu   : police monospace taille 20, pas de numéros de ligne, fenêtre maximisée au démarrage.
Pourquoi  : confort de lecture."
  (should (equal (format "%s" (font-get doom-font :family)) "monospace"))
  (should (eq 20 (font-get doom-font :size)))
  (should (null display-line-numbers-type))
  (should (memq 'toggle-frame-maximized window-setup-hook)))

;;;; my-editing
(ert-deftest my-editing/reglages ()
  "Objectif : réglages d'édition.
Attendu   : complétion sans casse, variables locales acceptées, rechargement automatique, kill-whole-line.
Pourquoi  : comportement d'édition attendu au quotidien."
  (should completion-ignore-case)
  (should (eq enable-local-variables :all))
  (should global-auto-revert-mode)
  (should kill-whole-line))

(ert-deftest my-editing/final-newline-global ()
  "Objectif : retour à la ligne final.
Attendu   : require-final-newline vaut t par défaut pour tous les buffers.
Pourquoi  : un setq simple ne réglerait que le buffer courant : il faut setq-default."
  (should (eq t (default-value 'require-final-newline))))

(ert-deftest my-editing/apostrophe-est-ponctuation ()
  "Objectif : syntaxe de l'apostrophe.
Attendu   : l'apostrophe est une ponctuation en mode texte et en Emacs Lisp.
Pourquoi  : « l'agenda » se découpe en deux mots pour les déplacements et la complétion."
  (with-temp-buffer
    (text-mode)
    (should (eq ?. (char-syntax ?'))))
  (with-temp-buffer
    (emacs-lisp-mode)
    (should (eq ?. (char-syntax ?')))))
