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
             "pilotage/my-agenda-tag" "pilotage/my-schedweek" "versionnement/my-autocommit"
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

(defun test-date-repetee (days repeteur)
  "Horodatage Org actif à DAYS jours d'aujourd'hui, avec le REPETEUR (ex. \"+1w\")."
  (format-time-string (concat "<%Y-%m-%d %a " repeteur ">") (time-add nil (days-to-time days))))

(defun test-write-file (dir name content)
  (let ((f (expand-file-name name dir)))
    (make-directory (file-name-directory f) t)
    (with-temp-file f (insert content))
    f))

;;; Profils d'environnement

(defun test-env-reload (my-env msystem)
  "Recharge my-env.el avec MY_ENV/MSYSTEM, puis rétablit le profil de test."
  (let ((old-env (getenv "MY_ENV")) (old-sys (getenv "MSYSTEM"))
        (find-file-hook find-file-hook) (doom-theme nil) res)
    (unwind-protect
        (progn
          (setenv "MY_ENV" my-env) (setenv "MSYSTEM" msystem)
          (load (expand-file-name "lisp/environnement/my-env" test-root) nil 'nomessage)
          (setq res (list :org org-directory :tmp org-tmp-directory
                          :theme doom-theme
                          :ro (memq 'my-read-only find-file-hook))))
      (setenv "MY_ENV" old-env) (setenv "MSYSTEM" old-sys)
      (load (expand-file-name "lisp/environnement/my-env" test-root) nil 'nomessage))
    res))

;;; Spécification par l'exemple (test/<domaine>/exemples/)
;;
;; Chaque domaine décrit ses cas dans des fichiers Org lisibles sans Lisp :
;;  - en-tête de commentaires : « # OBJECTIF : … », « # ATTENDU : … »,
;;    « # POURQUOI : … » (et « # RÈGLE : … » pour l'audit) ;
;;  - tableaux Org (#+NAME: …) : une ligne = un cas, avec sa colonne « pourquoi » ;
;;  - paires entrée / attendu pour les transformations.
;; Les dates sont RELATIVES, pour que les exemples restent vrais dans le temps :
;;   {{J}}     aujourd'hui            {{J+8}} dans 8 jours     {{J-8}} il y a 8 jours
;;   {{ANNEE}} année courante         {{SEMAINE_ISO}} semaine ISO courante (2026-W49)
;;   {{DATE}}  date du jour sans le nom du jour (2026-12-06)
;;   {{ANNEE_ISO}} année de la semaine ISO (celle des arbres de dates par semaine)
;; Dans un fichier « attendu », {{HORODATAGE}} accepte n'importe quel horodatage
;; Org [...] et {{...}} n'importe quel texte sur la ligne.

(defun test-exemple-dir (domaine)
  "Dossier des exemples du DOMAINE (ex. \"audit\")."
  (expand-file-name (format "test/%s/exemples/" domaine) test-root))

(defun test-exemple-dates (texte)
  "Remplace dans TEXTE les jetons de date relatifs ({{J}}, {{J+n}}, {{J-n}}…)."
  (let ((case-fold-search nil))
    (setq texte
          (replace-regexp-in-string
           "{{J\\(?:\\([+-]\\)\\([0-9]+\\)\\)?}}"
           (lambda (m)
             (let* ((signe (match-string 1 m))
                    (n (if signe (string-to-number (match-string 2 m)) 0))
                    (jours (if (equal signe "-") (- n) n)))
               (format-time-string "%Y-%m-%d %a" (time-add nil (days-to-time jours)))))
           texte t t))
    (setq texte (replace-regexp-in-string "{{ANNEE_ISO}}" (format-time-string "%G") texte t t))
    (setq texte (replace-regexp-in-string "{{ANNEE}}" (format-time-string "%Y") texte t t))
    (setq texte (replace-regexp-in-string "{{DATE}}" (format-time-string "%Y-%m-%d") texte t t))
    (replace-regexp-in-string "{{SEMAINE_ISO}}" (format-time-string "%G-W%V") texte t t)))

(defun test-exemple-lire (fichier)
  "Contenu de FICHIER, dates relatives remplacées."
  (with-temp-buffer
    (insert-file-contents fichier)
    (test-exemple-dates (buffer-string))))

(defun test-exemple-ecrire (source destination)
  "Copie SOURCE vers DESTINATION en remplaçant les dates relatives."
  (make-directory (file-name-directory destination) t)
  (with-temp-file destination (insert (test-exemple-lire source)))
  destination)

(defun test-exemple-copier-dossier (source destination)
  "Copie récursivement le dossier SOURCE vers DESTINATION (dates remplacées)."
  (dolist (f (directory-files-recursively source "" nil))
    (test-exemple-ecrire f (expand-file-name (file-relative-name f source) destination)))
  (file-name-as-directory destination))

(defun test-exemple-sans-commentaires (texte)
  "TEXTE sans les lignes de commentaire Org « # … » (explications des exemples)."
  (replace-regexp-in-string "^# .*\n" "" texte))

(defun test-exemple-entete (fichier cle)
  "Valeur de la ligne « # CLE : valeur » de FICHIER (nil si absente)."
  (with-temp-buffer
    (insert-file-contents fichier)
    (goto-char (point-min))
    (when (re-search-forward (format "^# %s *: *\\(.*?\\) *$" (regexp-quote cle)) nil t)
      (match-string 1))))

(defun test-exemple-gabarit-regexp (attendu)
  "Expression régulière tirée du texte ATTENDU ({{HORODATAGE}}, {{...}})."
  (let ((morceaux (split-string attendu "\\({{HORODATAGE}}\\|{{\\.\\.\\.}}\\)")))
    (let ((jetons nil) (debut 0))
      (while (string-match "{{HORODATAGE}}\\|{{\\.\\.\\.}}" attendu debut)
        (push (match-string 0 attendu) jetons)
        (setq debut (match-end 0)))
      (setq jetons (nreverse jetons))
      (concat "\\`"
              (mapconcat #'identity
                         (cl-loop for m in morceaux
                                  for i from 0
                                  collect (concat (regexp-quote m)
                                                  (pcase (nth i jetons)
                                                    ("{{HORODATAGE}}" "\\[[^]\n]+\\]")
                                                    ("{{...}}" "[^\n]*")
                                                    (_ ""))))
                         "")
              "\\'"))))

(defun test-exemple-conforme-p (attendu obtenu)
  "Non nil si OBTENU correspond au gabarit ATTENDU."
  (string-match-p (test-exemple-gabarit-regexp attendu) obtenu))

(defun test-exemple-table (fichier nom)
  "Lignes du tableau Org #+NAME: NOM de FICHIER (sans l'en-tête), cellules nettoyées.
Les dates relatives sont remplacées."
  (with-temp-buffer
    (insert (test-exemple-lire fichier))
    (org-mode)
    (goto-char (point-min))
    (unless (re-search-forward (format "^[ \t]*#\\+NAME: *%s[ \t]*$" (regexp-quote nom)) nil t)
      (error "Tableau %s absent de %s" nom fichier))
    (forward-line 1)
    (let ((lignes (cl-remove-if-not #'listp (org-table-to-lisp))))
      (mapcar (lambda (l) (mapcar #'string-trim l)) (cdr lignes)))))

(defun test-exemple-chemins (texte)
  "Remplace {{USER}}, {{GTD}}, {{ORG}}, {{TMP}} par les dossiers du profil courant."
  (dolist (p `(("{{USER}}" . ,user-directory) ("{{GTD}}" . ,gtd-directory)
               ("{{ORG}}" . ,org-directory) ("{{TMP}}" . ,org-tmp-directory)))
    (setq texte (replace-regexp-in-string (regexp-quote (car p)) (cdr p) texte t t)))
  texte)

(defun test-exemple-affichage (valeur)
  "VALEUR telle qu'écrite dans un tableau : texte brut pour une chaîne, sinon sa forme Lisp."
  (if (stringp valeur) valeur (prin1-to-string valeur)))

(defun test-exemple-verifier-reglages (fichier nom)
  "Vérifie le tableau NOM de FICHIER : | variable | valeur | pourquoi |.
La valeur affichée de chaque variable (valeur par défaut) doit être celle du tableau."
  (let ((lignes (test-exemple-table fichier nom)))
    (should lignes)
    (dolist (l lignes)
      (let* ((var (intern (car l)))
             (attendu (test-exemple-chemins (nth 1 l))))
        (ert-info ((format "%s : attendu %s — %s" var attendu (nth 2 l)))
          (should (boundp var))
          (should (equal attendu (test-exemple-affichage (default-value var)))))))))

(defun test-exemple-verifier-raccourcis (fichier nom)
  "Vérifie le tableau NOM de FICHIER : | touche | carte | commande | pourquoi |.
carte = global ou le nom d'une keymap (ex. org-mode-map)."
  (let ((lignes (test-exemple-table fichier nom)))
    (should lignes)
    (dolist (l lignes)
      (pcase-let ((`(,touche ,carte ,commande . ,_) l))
        (ert-info ((format "%S" l))
          (should (eq (intern commande)
                      (if (equal carte "global")
                          (global-key-binding (kbd touche))
                        (lookup-key (symbol-value (intern carte)) (kbd touche))))))))))

(defun test-exemple-valeur (cellule)
  "Valeur Lisp d'une CELLULE de tableau : t, nil, nombre, \"texte\", symbole…"
  (car (read-from-string cellule)))

(defun test-exemple-liste (cellule)
  "Liste des éléments d'une CELLULE séparés par « ; » (vide → nil)."
  (unless (member cellule '("" "—" "-"))
    (mapcar #'string-trim (split-string cellule ";" t "[ \t]+"))))

;;; Fixture GTD pour la couche MCP (test/mcp/)

(defvar org-default-travail-file nil)
(defvar org-default-point-file nil)
(defvar org-default-perso-travail-file nil)
(defvar org-default-perso-point-file nil)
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
