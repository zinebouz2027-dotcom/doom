;;; my-org-late.el --- Réglages Org après chargement d'Org -*- lexical-binding: t; -*-

;;; Commentary:
;; Phase 2 (voir config.el) : Org vient d'être chargé par (require 'org-drill)
;; et Doom vient d'appliquer ses valeurs par défaut pour Org / Org-roam.
;; Les affectations ci-dessous les écrasent : elles doivent rester ici.

;;; Code:

;;;; org-drill (révisions espacées)

(setq org-drill-directory org-directory)   ; suit le Profil d'environnement
(setq org-drill-scope 'directory)

;;;; org-download

(add-hook 'dired-mode-hook 'org-download-enable)

;;;; Org-roam

;; Dois être après org-drill sinon la configuration ne fonctionne pas
(setq org-roam-node-display-template "${doom-hierarchy:*}")

;;;; Messages

;; *Messages* réactivé (1000 lignes, valeur par défaut d'Emacs) pour pouvoir
;; diagnostiquer les erreurs.
(setq-default message-log-max 1000)
;; NB : cette affectation n'active PAS `reveal-mode' (il faudrait appeler la
;; fonction) ; conservée telle quelle pour ne rien changer au comportement.
(setq reveal-mode t)

;;;; Fichiers Org

(setq org-default-notes-file (concat org-tmp-directory "InboxMail.txt"))
;; Inbox et Journal : toujours dans RoamNotes/Tmp/, quel que soit le profil
;; (org-tmp-directory ne contient Tmp/ que sur le profil Windows travail).
(setq org-default-travail-file (concat org-directory "Tmp/AClasser.txt"))
(make-directory (file-name-directory org-default-travail-file) t)
(setq org-default-point-file (concat org-directory "Tmp/journal.txt"))
;; Leurs équivalents personnels (captures Pt, Pn, Pj, Pp, PD, Pw).
(setq org-default-perso-travail-file (concat org-directory "Tmp/PersoAClasser.txt"))
(setq org-default-perso-point-file (concat org-directory "Tmp/PersoJournal.txt"))

;; Tous les .txt sous org-directory, calculé une fois au démarrage.
(setq org-agenda-files (directory-files-recursively org-directory "\\.txt$"))

;; Un fichier d'archive par fichier source : Archive/MesProjets.txt_archive.txt
;; (%s = nom du fichier source, sans dossier).
(setq org-archive-location (concat gtd-directory "Archive/%s_archive.txt::"))

(setq org-roam-directory org-directory)
;; Déjà réglé dans my-roam.el ; réaffirmé ici, après la configuration de Doom.
(setq org-roam-completion-everywhere t)

;;; my-org-late.el ends here
