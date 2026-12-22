;;; $DOOMDIR/config.el -*- lexical-binding: t; -*-

;; Place your private configuration here! Remember, you do not need to run 'doom
;; sync' after modifying this file!
;;
;; Ce fichier ne fait que charger les modules de lisp/, DANS UN ORDRE PRÉCIS.
;; lisp/ est organisé par sous-domaine (voir README.org et docs/ddd/).
;;
;; ┌──────────────────────────────────────────────────────────────────────────┐
;; │ L'ORDRE COMPTE. La configuration se déroule en deux phases séparées par   │
;; │ (require 'org-drill) : charger org-drill charge Org, ce qui exécute la     │
;; │ configuration Org / Org-roam de Doom (qui fixe ses propres valeurs pour   │
;; │ org-capture-templates, org-default-notes-file,                           │
;; │ org-roam-node-display-template, …).                                      │
;; │  - Phase 1 : réglages faits AVANT ce chargement.                         │
;; │  - Phase 2 : réglages qui doivent ÉCRASER ceux de Doom.                  │
;; │ Ne pas déplacer un réglage d'une phase à l'autre sans le vouloir :        │
;; │ test/run-equivalence.sh le détecte.                                     │
;; └──────────────────────────────────────────────────────────────────────────┘

;; Some functionality uses this to identify you, e.g. GPG configuration, email
;; clients, file templates and snippets.
;;(setq user-full-name "John Doe"
;;      user-mail-address "john.doe@aol.com")

;;;; ── Phase 1 : avant le chargement d'Org ──────────────────────────────────

(load! "lisp/environnement/my-log")          ; journal de démarrage (fonction `mylog')
(load! "lisp/environnement/my-env")          ; MY_ENV, répertoires, thème, mode lecture seule
(load! "lisp/poste-de-travail/my-ui")        ; polices, affichage, fenêtre
(load! "lisp/poste-de-travail/my-editing")   ; comportement de l'édition
(load! "lisp/poste-de-travail/my-completion") ; complétion : ~motif, M-. / M-§ (roam), M-/ (mots)
(load! "lisp/noyau/gtd-modele")              ; noyau partagé : groupes de TodoKeyword
(load! "lisp/noyau/my-org")                  ; réglages Org de base
(load! "lisp/pilotage/my-agenda")            ; vues d'agenda personnalisées
(load! "lisp/poste-de-travail/my-navigation") ; dogears, raccourcis, accès rapide aux fichiers
(load! "lisp/connaissance/my-roam")          ; Org-roam et org-roam-ui

;;;; ── Phase 2 : après le chargement d'Org ──────────────────────────────────

;; ⚠ Charge Org (et donc la configuration Org / Org-roam de Doom).
(require 'org-drill)

(load! "lisp/environnement/my-org-late")     ; fichiers Org, org-drill, org-roam (écrase Doom)
(load! "lisp/capture/my-capture")            ; modèles de capture
(load! "lisp/pilotage/my-agenda-tag")        ; agenda par TagActeur (M-a / M-A)
(load! "lisp/pilotage/my-schedweek")         ; M-x schedweek : répétition les jours ouvrés
(load! "lisp/versionnement/my-autocommit")   ; commit git automatique à chaque sauvegarde
(load! "lisp/audit/gtd-audit")               ; AuditFormel (RULE-…)
(load! "lisp/ingestion/inbox-mail")          ; tri de l'InboxMail

;;;; ── Couche MCP (Open Host Service) ───────────────────────────────────────
;; Ne démarre rien : définit 5 serveurs que le client MCP active via
;; emacs-mcp-stdio.sh --init-function=… (voir docs/mcp.org).
(load! "lisp/mcp/mcp-gtd-commun")
(load! "lisp/mcp/gtd-audit-mcp")      ; lecture : AuditFormel
(load! "lisp/mcp/gtd-pilotage-mcp")   ; lecture : Pilotage + Référentiel des tags
(load! "lisp/mcp/gtd-revue-mcp")      ; lecture : règles et weekly pour l'AuditIA
(load! "lisp/mcp/gtd-tags-mcp")       ; lecture : tags dans MesProjets perso et pro
(load! "lisp/mcp/gtd-saisie-mcp")     ; ÉCRITURE : Capture + Ingestion InboxMail
(load! "lisp/mcp/mcp-gtd")            ; catalogue : M-x mcp-gtd-commandes-claude
