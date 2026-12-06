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

;; Même ordre que config.el (lisp/ est organisé par sous-domaine).
(dolist (m '("environnement/my-log" "environnement/my-env"
             "poste-de-travail/my-ui" "poste-de-travail/my-editing"
             "poste-de-travail/my-completion"
             "noyau/gtd-modele" "noyau/my-org" "pilotage/my-agenda"
             "poste-de-travail/my-navigation" "connaissance/my-roam"))
  (test-load-module m))
(require 'org-drill)
(dolist (m '("environnement/my-org-late" "capture/my-capture"
             "pilotage/my-agenda-tag" "versionnement/my-autocommit"
             "audit/gtd-audit" "ingestion/inbox-mail"))
  (test-load-module m))
;; Couche MCP : avec le bouchon test/stubs/mcp-server-lib.el, sauf si le test
;; d'intégration a déjà chargé la vraie bibliothèque.
(require 'mcp-server-lib)
(dolist (m '("mcp/mcp-gtd-commun" "mcp/gtd-audit-mcp" "mcp/gtd-pilotage-mcp"
             "mcp/gtd-revue-mcp" "mcp/gtd-tags-mcp" "mcp/gtd-saisie-mcp"
             "mcp/mcp-gtd"))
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

;;; Fixture GTD pour la couche MCP (test/mcp/)

(defvar org-default-travail-file nil)
(defvar org-default-point-file nil)
(defvar org-default-notes-file nil)
(defvar gtd-directory nil)

(defconst test-mcp-todo
  "#+TODO: AREA PROJET OBJECTIF NEXT TODO WAITING DELEGATED TODELEGATE SOMEDAY HABIT TOREVIEW | DONE\n")

(defun test-mcp-org-dir ()
  "org-directory temporaire : allTag.csv, MesProjets.txt, Tmp/AClasser.txt, Tmp/InboxMail.txt."
  (let ((dir (file-name-as-directory (make-temp-file "mcp-gtd-" t))))
    (test-write-file dir "allTag.csv"
                     "@Bob;bob@x.com;personne\n@Alice;alice@x.com;personne\nprojet1;;tag\n")
    (test-write-file
     dir "MesProjets.txt"
     (concat test-mcp-todo
             "* PROJET [#A] Projet actif :projet1:\nDEADLINE: " (test-date 20) "\n"
             "** OBJECTIF But\nUn corps.\n"
             "** NEXT Agir avec Bob :Bob:\n"
             "** DELEGATED Faire relire :@Bob:\nSCHEDULED: " (test-date 10) "\n"
             "* PROJET Projet sans action\n** OBJECTIF But B\ncorps\n** Note\n"
             "* TOREVIEW " (format-time-string "[%Y-%m-%d %a %H:%M]") "Réunion\n"
             "** NEXT Secret sous toreview :@Bob:\n"
             "* TODO Tag inconnu :inconnu:\n"))
    (test-write-file dir "Tmp/AClasser.txt" (concat test-mcp-todo "* Inbox\n** TODO Existant\n* Autre\n"))
    (test-write-file dir "Tmp/InboxMail.txt"
                     "** TODO Sujet mail bob@x.com\n*** Body\nBonjour\nTexte utile\n")
    dir))

(defmacro with-mcp-gtd (&rest body)
  "Exécute BODY avec un org-directory de test complet et des tags rechargés."
  (declare (indent 0))
  `(let* ((org-directory (test-mcp-org-dir))
          (gtd-directory org-directory)
          (org-agenda-files (list (expand-file-name "MesProjets.txt" org-directory)
                                  (expand-file-name "Tmp/AClasser.txt" org-directory)))
          (org-default-travail-file (expand-file-name "Tmp/AClasser.txt" org-directory))
          (org-default-notes-file (expand-file-name "Tmp/InboxMail.txt" org-directory))
          (fab-inbox-alltag-file (expand-file-name "allTag.csv" org-directory))
          (gtd-revue-mcp-weekly-dir (expand-file-name "WeeklyReview/" org-directory))
          (make-backup-files nil)
          my-variable-all-tag gtd-audit--csv-error gtd-audit--csv-loaded)
     (gtd-audit-load-tags)
     ,@body))

(defun test-mcp-contenu (relatif)
  "Contenu du fichier RELATIF à org-directory."
  (with-temp-buffer
    (insert-file-contents (expand-file-name relatif org-directory))
    (buffer-string)))

(defun test-mcp-outils (id)
  "Plist des outils enregistrés pour le serveur ID (bouchon), clé = :id."
  (mapcar (lambda (spec) (cons (plist-get (cdr spec) :id) (cdr spec)))
          (plist-get (gethash id mcp-stub-serveurs) :tools)))

(defmacro with-espaces-perso-pro (&rest body)
  "BODY avec deux espaces (perso, pro), chacun avec MesProjets.txt et allTag.csv."
  (declare (indent 0))
  `(let* ((racine (file-name-as-directory (make-temp-file "espaces-" t)))
          (perso (file-name-as-directory (expand-file-name "Perso/RoamNotes" racine)))
          (pro (file-name-as-directory (expand-file-name "Travail/RoamNotes" racine)))
          (org-directory pro)
          (gtd-tags-mcp-espaces (list (cons "perso" perso) (cons "pro" pro)))
          (make-backup-files nil))
     (test-write-file perso "allTag.csv" "@P;;context\nSport;;tag\n@Bob;bob@x.com;personne\n")
     (test-write-file perso "MesProjets.txt"
                      (concat test-mcp-todo
                              "* PROJET Courir un semi :Sport:\n** OBJECTIF Finir\nOk\n"
                              "** NEXT Acheter des chaussures :@P:\n"
                              "* NEXT Appeler Bob :@Bob:\n"))
     (test-write-file pro "allTag.csv" "@Bob;bob@x.com;personne\n@T;;context\n")
     (test-write-file pro "MesProjets.txt"
                      (concat test-mcp-todo
                              "* PROJET Migration :@T:\n** OBJECTIF Fini\nOk\n"
                              "** DELEGATED Tests de charge :@Bob:\nSCHEDULED: " (test-date 10) "\n"
                              "** NEXT Revue avec bob :bob:\n"
                              "* TOREVIEW " (format-time-string "[%Y-%m-%d %a]") "Réunion\n"
                              "** NEXT Secret :@Bob:\n"))
     ,@body))

(provide 'test-helper)
