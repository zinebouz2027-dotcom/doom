;;; test/test-helper.el --- Environnement de test sans Doom -*- lexical-binding: t; -*-
;; Simule les macros Doom (load!, after!, use-package!), isole HOME dans un
;; dossier temporaire, puis charge les modules de lisp/ dans l'ordre de config.el.
(require 'ert)
(require 'cl-lib)
(require 'subr-x)

(defconst test-root
  (file-name-directory (directory-file-name
                        (file-name-directory (or load-file-name buffer-file-name)))))
(add-to-list 'load-path (expand-file-name "test/stubs" test-root))

;; Fige le répertoire courant AVANT de changer HOME : un « ~/… » abrégé
;; pointerait sinon vers le HOME temporaire.
(setq default-directory (file-truename default-directory)
      command-line-default-directory default-directory)

;; Bac à sable : HOME, TEMP et cache temporaires ; profil Linux / PERSO.
(defconst test-home (make-temp-file "doom-test-home-" t))
(setenv "HOME" test-home)
(setenv "TEMP" test-home)
(setenv "XDG_CACHE_HOME" (expand-file-name ".cache" test-home))
(setenv "MSYSTEM" nil)
(setenv "MY_ENV" "PERSO")
(setq abbreviated-home-dir nil)

;; Macros et variables de Doom.
(defmacro load! (file &rest _)
  `(load (expand-file-name ,file test-root) nil 'nomessage))
(defmacro after! (pkg &rest body)
  `(with-eval-after-load ',pkg ,@body))
(defmacro use-package! (&rest _) nil)
(defvar doom-font nil)
(defvar doom-unicode-font nil)
(defvar doom-theme nil)
(defun company-mode (&rest _) nil)

(prefer-coding-system 'utf-8)
(require 'org)
(require 'org-id)
;; Pas de cache Org sur disque (sinon invite d'encodage bloquante en batch).
(setq org-element-cache-persistent nil org-persist-disable-when-emacs-Q t)
(require 'org-agenda)

(require 'dogears)   ; bouchon : `:init' de use-package l'appelle avant tout require
(make-directory (expand-file-name "Repos/Perso/RoamNotes" test-home) t)

(defvar test-loaded-modules nil "Modules chargés sans erreur.")
(defun test-load-module (name)
  (load (expand-file-name (concat "lisp/" name) test-root) nil 'nomessage)
  (push name test-loaded-modules))

;; Même ordre que config.el.
(dolist (m '("my-log" "my-env" "my-ui" "my-editing" "my-org" "my-agenda"
             "my-navigation" "my-roam"))
  (test-load-module m))
(require 'org-drill)
(dolist (m '("my-org-late" "my-capture" "my-agenda-tag" "my-autocommit"
             "gtd-audit" "inbox-mail"))
  (test-load-module m))

;; Le hook d'autocommit ne doit pas s'activer pendant les autres tests.
(remove-hook 'after-save-hook #'my/autocommit-after-save)

;;; Utilitaires

(defmacro with-org-buffer (text &rest body)
  "Exécute BODY dans un buffer Org contenant TEXT, point au début."
  (declare (indent 1))
  `(with-temp-buffer
     (let ((org-todo-keywords
            '((sequence "TODO" "NEXT" "WAITING" "DELEGATED" "TODELEGATE"
                        "SOMEDAY" "HABIT" "PROJET" "AREA" "OBJECTIF"
                        "TOREVIEW" "|" "DONE" "REVU"))))
       (insert ,text)
       (org-mode)
       (goto-char (point-min))
       ,@body)))

(defun test-goto-heading (title)
  "Place le point sur le heading contenant TITLE."
  (goto-char (point-min))
  (re-search-forward (concat "^\\*+ .*" (regexp-quote title)))
  (org-back-to-heading t))

(defun test-date (days)
  "Horodatage Org actif à DAYS jours d'aujourd'hui."
  (format-time-string "<%Y-%m-%d %a>" (time-add nil (days-to-time days))))

(defun test-write-file (dir name content)
  (let ((f (expand-file-name name dir)))
    (make-directory (file-name-directory f) t)
    (with-temp-file f (insert content))
    f))

(provide 'test-helper)
