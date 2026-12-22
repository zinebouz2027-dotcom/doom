;;; my-capture.el --- Modèles de capture Org -*- lexical-binding: t; -*-

;;; Commentary:
;; Phase 2 (voir config.el) : Doom définit ses propres modèles de capture au
;; chargement d'Org ; cette affectation doit donc venir APRÈS.
;;
;;   Touche  Modèle               Destination                        Pointage
;;   ------  -------------------  ---------------------------------  --------
;;   TX      Point XGZ            Journal (semaine)  org-default-point-file   oui
;;   Sk      Pause/kf             Journal (semaine)                   oui
;;   Sd      Détente              Journal (semaine)                   oui
;;   Sm      Mail, tri GTD        Journal (semaine)                   oui
;;   Ss      Suivi avec texte     Journal (semaine)                   oui
;;   t       TODO                 Inbox de org-default-travail-file  non
;;   n       NEXT                 Inbox de org-default-travail-file  non
;;   j       Journal              org-default-journal-file (jour)    oui
;;   p       Point (réunion)      Journal (semaine)                   oui
;;   f       Point FUTUR          Journal (semaine, date demandée)    non
;;   D       DailyReview          Journal (semaine)                   oui
;;   w       WeeklyReview         Journal (semaine)                   oui
;;   Pt Pn   TODO, NEXT perso     Inbox de org-default-perso-travail-file  non
;;   Pj Pp   Journal, Point perso org-default-perso-point-file        oui
;;   PD Pw   Daily, WeeklyReview perso  org-default-perso-point-file  oui
;;
;; « Pointage » = :clock-in t :clock-keep t (l'horloge démarre sur l'entrée
;; capturée et continue après la fin de la capture).

;;; Code:

;;;; Fragments communs

(defconst my/capture--tiroir-id
  ":PROPERTIES:\n:ID:       %(org-id-uuid)\n:END:"
  "Tiroir PROPERTIES avec un ID unique généré au moment de la capture.")

(defconst my/capture--preparation-reunion
  "** Mes objectifs
*** Objectif de la réunion
*** Quel est mon intention ?
*** Qu'est ce que je fais là ?
*** Message(s) à passer dans la réunion
*** Message(s) à exclure dans la réunion
*** Qu'est ce que je recherche de cette réunion
"
  "Questions de préparation de réunion des modèles « Point » et « Point FUTUR ».")

(defun my/capture--pointage-hebdo ()
  "Options : pointage à la capture, dans l'arbre de dates hebdomadaire."
  (list :clock-in t :clock-keep t :tree-type 'week))

(defun my/capture--point-hebdo (touche description modele &optional fichier)
  "Modèle TOUCHE/DESCRIPTION rangé sous « Journal », semaine du jour, pointé.
FICHIER est la variable du fichier de destination (défaut : `org-default-point-file')."
  `(,touche ,description entry
    (file+datetree ,(or fichier 'org-default-point-file) "Journal") ,modele
    ,@(my/capture--pointage-hebdo)))

;;;; Corps des modèles
(defconst my/capture-modele-xgz
  (concat "* TOREVIEW %U%?PointPerso [[id:bc779ee3-63b1-4f1a-9db9-f8d066926970][XGZ]]\n"
          my/capture--tiroir-id "\n"
          "** "))
(defconst my/capture-modele-hjl
  (concat "* TOREVIEW %U%?PointPerso [[id:72df85a1-b2f6-43ca-acf0-a25c31cce360][HJL]]\n"
          my/capture--tiroir-id "\n"
          "** "))
(defconst my/capture-modele-nsf
  (concat "* TOREVIEW %U%?PointPerso [[id:6cb8ce92-adae-46d9-90cd-7896e60963c7][NSF]]\n"
          my/capture--tiroir-id "\n"
          "** "))
(defconst my/capture-modele-csn
  (concat "* TOREVIEW %U%?PointPerso [[id:f9d6d0cf-ed47-46bf-b6ea-f634a788fbc8][CSN]]\n"
          my/capture--tiroir-id "\n"
          "** "))
(defconst my/capture-modele-dvl
  (concat "* TOREVIEW %U%?PointPerso [[id:de17ea6c-8950-4837-bdae-4737d1d3f8ad][DominiqueVITAL]]\n"
          my/capture--tiroir-id "\n"
          "** "))
(defconst my/capture-modele-evx
  (concat "* TOREVIEW %U%?PointPerso [[id:b5224679-8841-4e4a-af12-b172df91dca3][EmmanuelVIEUX]]\n"
          my/capture--tiroir-id "\n"
          "** "))

(defconst my/capture-modele-point
  (concat "* TOREVIEW %U%? \n"
          my/capture--tiroir-id "\n"
          my/capture--preparation-reunion
          "**  \n"))                    ; (sic) deux espaces après « ** »

(defconst my/capture-modele-point-futur
  (concat "* TOREVIEW %U%? \n"
          my/capture--tiroir-id "\n"
          my/capture--preparation-reunion
          "** \n"))                     ; (sic) un seul espace après « ** »

(defconst my/capture-modele-daily-review
  "* %U%?[[id:9a38d367-0444-4c71-88d4-f16d8f69eda4][DailyReview]]
:PROPERTIES:
:ID:       %(org-id-uuid)
:FREQUENCY: Quotidien
:DURATION: 10-15 min
:ROLE: Exécution
:END:
** Collecter rapidement
*** NEXT Noter toute pensée, idée ou préoccupation apparue depuis la veille
*** NEXT Capturer messages urgents non encore intégrés (mail, Teams, notes)
** Revue de l’agenda
*** NEXT Vérifier les rendez-vous du jour
*** NEXT Vérifier les échéances du jour
*** NEXT Vérifier les contraintes fortes de temps ou d’énergie
** Revue des prochaines actions
*** NEXT Parcourir les listes de Next Actions
*** NEXT Identifier les actions faisables aujourd’hui
*** NEXT [#A] Faire Tchigong
*** NEXT [#A] Faire Tchigong
*** NEXT [#A] Faire abdo taichi 
*** NEXT [#A] Faire abdo taichi 
*** NEXT [#A] Faire abdo taichi 
*** NEXT [#A] Faire abdo taichi
*** NEXT [#A] Faire 30min Anglais
*** NEXT [#A] Me répéter la liste des réponse génériques
*** NEXT [#A] Respirer dans le dos
*** NEXT [#A] Vérifier que je fais ma méditation sur les genoux pour pouvoir plier mes jambes 
Je réfléchi, laisse moi quelques instants
Si je comprends bien, tu me demandes
Que veux tu dire par
Tu veux dire que ?
Ce que tu veux savoir, c’est ?
Tu peux reformuler ? Juste pour être sûr(e) de bien répondre.
Je veux être sûr(e) de bien te suivre.
Attends, je veux être sûr(e) de bien m’exprimer
C’est une question intéressante, je veux y répondre avec justesse
C’est un sujet délicat, je vais essayer d’être clair(e).
Reformuler la question, si je comprends bien/pour faire<la qestion>il faut/
Je vais prendre un peu de recul avant de te répondre.
Alors attends
Laisse-moi deux secondes
Comment dire ça simplement
Bon, déjà
C’est pas évident, mais
Je vais essayer d’être clair(e)
C’est une bonne remarque
Tu soulèves un point important
Je ne l’avais pas vu comme ça
*** NEXT [#A] Souffler dans une paille et bouteille pendant 5s
*** NEXT Ignorer les projets (ne regarder que les actions)
** Choix du focus du jour
*** NEXT Sélectionner 1 à 3 actions clés maximum
*** NEXT Vérifier l’alignement avec les priorités actuelles
*** NEXT Évaluer la charge réaliste de la journée
** Préparation mentale
*** NEXT Clarifier la première action à faire (sans ambiguïté)
*** NEXT Décider consciemment ce qui ne sera PAS fait aujourd’hui
** Mini revue de fin de journée
*** NEXT Cocher les actions réalisées
*** NEXT Reporter ou requalifier les actions non faites
*** NEXT Capturer tout nouvel élément apparu dans la journée
")

(defconst my/capture-modele-weekly-review
  "* %U%?[[id:ff1f3c7b-14ae-4ba4-992a-df0f5943e05b][WeeklyReview]]
:PROPERTIES:
:ID:       %(org-id-uuid)
:FREQUENCY: Hebdomadaire
:DURATION: 45-90 min
:ROLE: Pilotage
:END:
** Collecter
*** NEXT Vider toutes les inbox (Org, mail, papier, notes, messages)
*** NEXT Capturer toutes les idées ouvertes ou préoccupations mentales
*** NEXT S’assurer qu’aucune information n’est hors système
** Clarifier
*** NEXT Traiter chaque élément collecté
*** NEXT Déterminer si l’élément est actionnable
*** NEXT Définir la Next Action si nécessaire
*** NEXT Créer ou mettre à jour les projets associés
*** NEXT Supprimer, archiver ou classer les éléments non actionnables
** Revue complète des projets
*** NEXT Parcourir tous les projets actifs
*** NEXT Vérifier qu’une Next Action claire existe pour chaque projet
*** NEXT Identifier les projets bloqués ou en attente
*** NEXT Fermer les projets terminés ou obsolètes
*** NEXT Regrouper en PROJET les actions d’une même AREA qui visent le même résultat
** Revue des listes clés
*** NEXT Waiting For
*** NEXT Someday / Maybe
*** NEXT Listes de responsabilités managériales
*** NEXT Engagements transverses / inter-équipes
** Revue de l’horizon proche
*** NEXT Priorités de la semaine à venir
*** NEXT Jalons importants ou livrables attendus
*** NEXT Risques ou tensions à anticiper
*** NEXT Capacité réelle vs charge prévue
** Préparation de la semaine
*** NEXT Identifier les actions critiques de la semaine
*** NEXT Préparer mentalement les réunions importantes
*** NEXT Ajuster les listes d’actions en conséquence
** Clôture de la weekly
*** NEXT Lancer l’audit sur chaque fichier GTD (M-x gtd-audit-buffer) et corriger les violations
*** NEXT Vérifier que le système est complet et fiable
*** NEXT Noter un point de vigilance ou d’amélioration
*** NEXT Se déclarer prêt pour la semaine suivante
")

;;;; Modèles

(setq org-capture-templates
      `(;; ── Personnes ──────────────────────────────────────────────────────
        ("T" "Personnes")
        ,(my/capture--point-hebdo "TX" "XGZ" my/capture-modele-xgz)
        ,(my/capture--point-hebdo "TN" "NSF" my/capture-modele-nsf)
        ,(my/capture--point-hebdo "TH" "HJL" my/capture-modele-hjl)
        ,(my/capture--point-hebdo "TC" "CSN" my/capture-modele-csn)
        ,(my/capture--point-hebdo "TV" "EVX" my/capture-modele-evx)
        ,(my/capture--point-hebdo "TD" "DVL" my/capture-modele-dvl)

        ;; ── Suivi du temps ─────────────────────────────────────────────────
        ("S" "Suivi")
        ,(my/capture--point-hebdo "Sk" "Pause/kf" "* %UPause/kf/management\n")
        ,(my/capture--point-hebdo "Sd" "Detente" "* %UDetente\n")
        ,(my/capture--point-hebdo "Sm" "Mail, trie GTD..." "* %UMail, trie GTD\n")
        ,(my/capture--point-hebdo "Ss" "Suivi avec texte"
                                  (concat "* %U%? \n" my/capture--tiroir-id))

        ;; ── Tâches ─────────────────────────────────────────────────────────
        ("t" "Todo" entry (file+headline org-default-travail-file "Inbox") "* TODO %?\n  %i\n  %a")
        ("n" "NEXT" entry (file+headline org-default-travail-file "Inbox") "* NEXT %?\n  %i\n  %a")

        ;; ── Journal ────────────────────────────────────────────────────────
        ("j" "Journal" entry (file+datetree org-default-point-file) "* %U"
         :clock-in t
         :clock-keep t)

        ;; ── Réunions ───────────────────────────────────────────────────────
        ,(my/capture--point-hebdo "p" "Point" my/capture-modele-point)
        ("f" "Point FUTUR"
         entry
         (file+olp+datetree org-default-point-file "Journal")
         ,my/capture-modele-point-futur
         :time-prompt t                 ; demande la date du point
         :tree-type week)

        ;; ── Revues GTD ─────────────────────────────────────────────────────
        ("D" "DailyReview"
         entry
         (file+olp+datetree org-default-point-file "Journal")
         ,my/capture-modele-daily-review
         ,@(my/capture--pointage-hebdo))
        ("w" "WeeklyReview"
         entry
         (file+olp+datetree org-default-point-file "Journal")
         ,my/capture-modele-weekly-review
         ,@(my/capture--pointage-hebdo))

        ;; ── Perso : comme t, n, j, p, D et w, dans les fichiers personnels ─
        ("P" "Perso")
        ("Pt" "Todo perso" entry (file+headline org-default-perso-travail-file "Inbox")
         "* TODO %?\n  %i\n  %a")
        ("Pn" "NEXT perso" entry (file+headline org-default-perso-travail-file "Inbox")
         "* NEXT %?\n  %i\n  %a")
        ("Pj" "Journal perso" entry (file+datetree org-default-perso-point-file) "* %U"
         :clock-in t
         :clock-keep t)
        ,(my/capture--point-hebdo "Pp" "Point perso" my/capture-modele-point
                                  'org-default-perso-point-file)
        ("PD" "DailyReview perso"
         entry
         (file+olp+datetree org-default-perso-point-file "Journal")
         ,my/capture-modele-daily-review
         ,@(my/capture--pointage-hebdo))
        ("Pw" "WeeklyReview perso"
         entry
         (file+olp+datetree org-default-perso-point-file "Journal")
         ,my/capture-modele-weekly-review
         ,@(my/capture--pointage-hebdo))))

;;; my-capture.el ends here

;;; Transforme les rdv
;;;; Titres de destination (olp) créés s'ils manquent
;; Les modèles du Journal visent (file+olp+datetree org-default-point-file "Journal").
;; Org exige que « * Journal » existe déjà, sinon :
;;   « Heading not found on level 1: Journal ».
;; On crée donc les titres manquants de l'olp juste avant la capture.

(defun my/capture--olp-cible (cible)
  "(FICHIER . OLP) de la destination CIBLE si elle utilise un chemin de titres."
  (pcase cible
    (`(,(or 'file+olp 'file+olp+datetree 'file+datetree) ,fichier . ,olp)
     (when olp
       (cons (expand-file-name (if (symbolp fichier) (symbol-value fichier) fichier)
                               org-directory)
             olp)))))

(defun my/capture-assurer-olp (fichier olp)
  "Crée dans FICHIER les titres de OLP (liste de chaînes) qui manquent."
  (with-current-buffer (find-file-noselect fichier)
    (org-with-wide-buffer
     (let ((niveau 1) (debut (point-min)) (fin (point-max)) (modifie nil))
       (dolist (titre olp)
         (goto-char debut)
         (if (re-search-forward
              (format "^\\*\\{%d\\} +%s[ \t]*\\(:.*:\\)?[ \t]*$" niveau (regexp-quote titre))
              fin t)
             (progn (beginning-of-line)
                    (setq debut (point)
                          fin (save-excursion (org-end-of-subtree t t) (point))))
           (goto-char fin)
           (unless (bolp) (insert "\n"))
           (setq debut (point))
           (insert (make-string niveau ?*) " " titre "\n")
           (setq fin (point) modifie t))
         (setq niveau (1+ niveau)))
       (when modifie (save-buffer))))))

(require 'gtd-modele)

;; Fichiers perso : créés à la première capture. Chaque fichier GTD porte sa
;; propre ligne #+TODO: ; sans elle, NEXT ou TOREVIEW ne seraient pas reconnus.
(defconst my/capture-fichiers-perso
  '((org-default-perso-travail-file . org-default-travail-file)
    (org-default-perso-point-file   . org-default-point-file))
  "(FICHIER-PERSO . FICHIER-SOURCE) : variables ; la source fournit les lignes #+TODO:.")

(defun my/capture--lignes-todo (fichier)
  "Lignes #+TODO: (et variantes SEQ_TODO, TYP_TODO) de FICHIER, ou \"\"."
  (if (not (file-readable-p fichier)) ""
    (with-temp-buffer
      (insert-file-contents fichier)
      (let ((case-fold-search t) lignes)
        (while (re-search-forward "^#\\+\\(?:SEQ_\\|TYP_\\)?TODO:.*$" nil t)
          (push (concat (match-string 0) "\n") lignes))
        (apply #'concat (nreverse lignes))))))

(defun my/capture--lignes-todo-completes-p (lignes)
  "Non nil si LIGNES (#+TODO:) déclarent tous les TodoKeyword de référence."
  (let (mots)
    (dolist (ligne (split-string lignes "\n" t))
      (dolist (mot (split-string (replace-regexp-in-string "\\`[^:]*:" "" ligne)))
        (push (replace-regexp-in-string "(.*\\'" "" mot) mots))) ; NEXT(n) → NEXT
    (cl-subsetp (remove "|" gtd-modele-todo-keywords) mots :test #'equal)))

(defun my/capture--entete-todo (source)
  "Lignes #+TODO: d'un nouveau fichier perso.
Celles du fichier SOURCE si elles sont complètes, sinon la séquence de
référence `gtd-modele-todo-keywords'."
  (let ((lignes (my/capture--lignes-todo source)))
    (if (my/capture--lignes-todo-completes-p lignes) lignes
      (format "#+TODO: %s\n" (string-join gtd-modele-todo-keywords " ")))))

(defun my/capture-assurer-fichier-perso (variable)
  "Crée le fichier perso désigné par VARIABLE s'il n'existe pas.
En-tête : #+FILETAGS: :@P: et une ligne #+TODO: toujours complète (voir
`my/capture--entete-todo').
Un fichier existant n'est jamais modifié."
  (when-let* ((source (cdr (assq variable my/capture-fichiers-perso)))
              (fichier (symbol-value variable)))
    (unless (or (file-exists-p fichier) (find-buffer-visiting fichier))
      (make-directory (file-name-directory fichier) t)
      (let ((entete (concat "#+FILETAGS: :@P:\n"
                            (my/capture--entete-todo (symbol-value source))))
            (coding-system-for-write 'utf-8-unix))
        (with-temp-file fichier (insert entete)))
      ;; org-agenda-files est calculé au démarrage : ajouter le nouveau fichier.
      (when (listp org-agenda-files)
        (add-to-list 'org-agenda-files fichier t)))))

(defun my/capture--avant-cible (&optional cible &rest _)
  "Avant de placer la capture : prépare le fichier perso et les titres d'olp de CIBLE."
  (pcase (or cible (org-capture-get :target))
    (`(,_ ,(and variable (pred symbolp)) . ,_)
     (my/capture-assurer-fichier-perso variable)))
  (pcase (my/capture--olp-cible (or cible (org-capture-get :target)))
    (`(,fichier . ,olp)
     (make-directory (file-name-directory fichier) t)
     (my/capture-assurer-olp fichier olp))))

(with-eval-after-load 'org-capture
  (advice-add 'org-capture-set-target-location :before #'my/capture--avant-cible))

(defun fpe-paste-personnes ()
  "Colle une liste `NOM, Prénom;` sous forme de liens [[roam:PrénomNOM]]. Ignore le suffixe `(EXT)` placé après le prénom."
  (interactive)
  (let* ((text (or (gui-get-selection 'CLIPBOARD 'UTF8_STRING)
                   (current-kill 0 t)))
         (items (split-string text ";" t "[ \t\n\r]+")))
    (insert
     (mapconcat
      (lambda (item)
        (if (string-match
             "\\`[ \t\n\r]*\\([^,]+?\\)[ \t]*,[ \t]*\\(.+?\\)[ \t\n\r]*\\'"
             item)
            (let* ((nom (string-trim (match-string 1 item)))
                   (prenom (string-trim (match-string 2 item)))
                   ;; Supprime (EXT) en fin de prénom
                   (prenom (string-trim
                            (replace-regexp-in-string
                             "[ \t]*(EXT)[ \t]*\\'" "" prenom))))
              (format "[[roam:%s%s]]" prenom nom))
          item))
      items
      "\n"))))
(global-set-key
 (kbd "M-p")
 #'fpe-paste-personnes)
