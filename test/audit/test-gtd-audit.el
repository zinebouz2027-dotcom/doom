;;; test-gtd-audit.el -*- lexical-binding: t; -*-
(require 'test-helper)

(defun test-gtd-dir ()
  (let ((dir (file-name-as-directory (make-temp-file "gtd-" t))))
    (test-write-file dir "allTag.csv"
                     "Tag;Mail;Type\n@Bob;bob@x.com;personne\n@Alice;alice@x.com;personne\nprojet1;;tag\n")
    dir))

(defmacro with-gtd (&rest body)
  `(let ((org-directory (test-gtd-dir))
         my-variable-all-tag gtd-audit--csv-error gtd-audit--csv-loaded)
     (gtd-audit-load-tags)
     ,@body))

(defun test-gtd-rules (text)
  "Règles violées par TEXT."
  (with-gtd
   (with-org-buffer text
     (mapcar #'cadr (gtd-audit-buffer)))))

(ert-deftest gtd-audit/lecture-csv ()
  "Objectif : allTag.csv est lu dans my-variable-all-tag.
Attendu   : 3 lignes lues ; tags connus = @Alice @Bob Alice Bob projet1 ; @Bob est un TagActeur, projet1 non.
Pourquoi  : chaque personne donne deux tags valides (TagActeur @Nom et TagContributeur Nom) ; les autres types ne sont pas des acteurs."
  (with-gtd
   (should (= 3 (length my-variable-all-tag)))
   (should (equal (car my-variable-all-tag) '("@Bob" "bob@x.com" "personne" nil)))
   (should-not gtd-audit--csv-error)
   (should (equal (sort (gtd-audit--known-tags) #'string<)
                  '("@Alice" "@Bob" "Alice" "Bob" "projet1")))
   (should (gtd-audit--actor-p "@Bob"))
   (should-not (gtd-audit--actor-p "projet1"))))

(ert-deftest gtd-audit/csv-absent ()
  "Objectif : allTag.csv absent.
Attendu   : le chargement échoue et l'ErreurConfiguration est mémorisée (« Cannot read »).
Pourquoi  : une seule erreur de configuration, au lieu d'une violation pour chaque tag."
  (let ((org-directory (make-temp-file "vide-" t)) gtd-audit--csv-error)
    (should-not (gtd-audit-load-tags))
    (should (string-match-p "Cannot read" gtd-audit--csv-error))))

(ert-deftest gtd-audit/semaine ()
  "Objectif : calcul de la SemaineCourante.
Attendu   : la semaine commence un lundi ; aujourd'hui est dedans ; J+8 est futur, J-8 ne l'est pas.
Pourquoi  : toutes les règles de dates reposent sur ces bornes."
  (let ((w (gtd-audit--week)))
    (should (= 1 (decoded-time-weekday (decode-time (car w)))))
    (should (gtd-audit--this-week-p (format-time-string "<%Y-%m-%d>") w))
    (should (gtd-audit--future-p (test-date 8) w))
    (should-not (gtd-audit--future-p (test-date -8) w))))

(ert-deftest gtd-audit/projet-conforme ()
  "Objectif : un PROJET complet ne déclenche rien.
Attendu   : aucune violation.
Pourquoi  : il a une DEADLINE future, un OBJECTIF en premier avec un corps, une NEXT datée dans 10 jours et un tag déclaré."
  (should-not (test-gtd-rules
               (concat "* PROJET Projet :projet1:\nDEADLINE: " (test-date 30) "\n"
                       "** OBJECTIF But\nUn corps.\n"
                       "** NEXT Agir\nSCHEDULED: " (test-date 10) "\n"))))

(ert-deftest gtd-audit/projet-sans-objectif-ni-action ()
  "Objectif : PROJET qui n'a qu'une note.
Attendu   : violations ObjectifUniqueEnPremier et ProjetPasUniquementHabit.
Pourquoi  : pas d'OBJECTIF en premier, et aucune action pour avancer."
  (let ((r (test-gtd-rules "* PROJET P\n** Note\n")))
    (should (member "RULE-PROJECT-ObjectifUniqueEnPremier" r))
    (should (member "RULE-HABIT-ProjetPasUniquementHabit" r))))

(ert-deftest gtd-audit/area-objectif-pas-en-premier ()
  "Objectif : AREA dont l'OBJECTIF est en second.
Attendu   : violation RULE-AREA-ObjectifUniqueEnPremier.
Pourquoi  : une Note précède l'OBJECTIF."
  (should (member "RULE-AREA-ObjectifUniqueEnPremier"
                  (test-gtd-rules "* AREA A\n** Note\n** OBJECTIF O\ncorps\n"))))

(ert-deftest gtd-audit/objectif ()
  "Objectif : OBJECTIF daté, sans texte, avec un enfant.
Attendu   : trois violations : CorpsNonVide, SansPlanification, SansChildren.
Pourquoi  : le tiroir PROPERTIES ne compte pas comme texte, la SCHEDULED et l'enfant sont interdits."
  (let ((r (test-gtd-rules (concat "* OBJECTIF O\nSCHEDULED: " (test-date 3)
                                   "\n:PROPERTIES:\n:ID: x\n:END:\n** Enfant\n"))))
    (should (member "RULE-OBJECTIF-CorpsNonVide" r))
    (should (member "RULE-OBJECTIF-SansPlanification" r))
    (should (member "RULE-OBJECTIF-SansChildren" r))))

(ert-deftest gtd-audit/tag-non-declare ()
  "Objectif : tag non déclaré dans allTag.csv.
Attendu   : « inconnu » est signalé ; « Bob » (TagContributeur) ne l'est pas.
Pourquoi  : seuls les tags de allTag.csv sont autorisés, avec ou sans @ pour une personne."
  (should (member "RULE-TAG-TagDeclareDansListe" (test-gtd-rules "* Note :inconnu:\n")))
  (should-not (test-gtd-rules "* Note :Bob:\n")))

(ert-deftest gtd-audit/next-et-todo ()
  "Objectif : dates des NEXT et des TODO.
Attendu   : NEXT datée du passé : violation ; NEXT sans date : conforme ; TODO sans date : conforme ; TODO daté (futur ou passé) : violation.
Pourquoi  : une NEXT datée doit l'être après cette semaine ; un TODO n'est pas clarifié, donc pas daté."
  (should (member "RULE-NEXT-PlanificationFuturObligatoire"
                  (test-gtd-rules (concat "* NEXT a\nSCHEDULED: " (test-date -3) "\n"))))
  (should-not (test-gtd-rules "* NEXT sans date\n"))
  ;; RULE-TODO-Planification : un HeadingTodo n'a ni SCHEDULED ni DEADLINE.
  (should-not (test-gtd-rules "* TODO a\n"))
  (should (member "RULE-TODO-Planification"
                  (test-gtd-rules (concat "* TODO a\nSCHEDULED: " (test-date 10) "\n"))))
  (should (member "RULE-TODO-Planification"
                  (test-gtd-rules (concat "* TODO a\nDEADLINE: " (test-date -2) "\n")))))

(ert-deftest gtd-audit/waiting ()
  "Objectif : TagActeur et date des délégations.
Attendu   : WAITING sans acteur ni date : deux violations ; DELEGATED avec deux acteurs : violation ; WAITING avec acteur hérité du parent : conforme.
Pourquoi  : un seul responsable, héritage compris, et une date pour ne pas oublier."
  (let ((r (test-gtd-rules "* WAITING a\n")))
    (should (member "RULE-WAITING-TagActeurUnique" r))
    (should (member "RULE-WAITING-PlanificationObligatoire" r)))
  (should (member "RULE-DELEGATED-TagActeurUnique"
                  (test-gtd-rules (concat "* DELEGATED a :@Bob:@Alice:\nDEADLINE: " (test-date 2) "\n"))))
  ;; Acteur hérité du parent.
  (should-not (test-gtd-rules (concat "* Dossier :@Bob:\n** WAITING a\nSCHEDULED: " (test-date 2) "\n"))))

(ert-deftest gtd-audit/someday-et-habit ()
  "Objectif : SOMEDAY datée, HABIT sans répéteur, HABIT avec répéteur.
Attendu   : violations pour les deux premiers ; le HABIT avec .+1d est conforme.
Pourquoi  : SOMEDAY = sans engagement donc sans date ; HABIT = récurrent donc répéteur obligatoire."
  (should (member "RULE-SOMEDAY-SansPlanification"
                  (test-gtd-rules (concat "* SOMEDAY a\nSCHEDULED: " (test-date 2) "\n"))))
  (should (member "RULE-HABIT-ScheduledAvecRepetition"
                  (test-gtd-rules (concat "* HABIT a\nSCHEDULED: " (test-date 2) "\n"))))
  (should-not (test-gtd-rules (concat "* HABIT a\nSCHEDULED: " (test-date-repetee 0 ".+1d") "\n"))))

(ert-deftest gtd-audit/toreview ()
  "Objectif : format et date des TOREVIEW, et exclusion de leur contenu.
Attendu   : sans date : Format ; date d'il y a 8 jours : DateReview ; date du jour : conforme ; un TODO sous un TOREVIEW est ignoré.
Pourquoi  : les notes de réunion se clarifient dans la semaine et leur contenu n'est pas audité."
  (should (member "RULE-TOREVIEW-Format" (test-gtd-rules "* TOREVIEW sans date\n")))
  (should (member "RULE-TOREVIEW-DateReview" (test-gtd-rules (format-time-string "* TOREVIEW [%Y-%m-%d %a]vieux\n" (time-add nil (days-to-time -8))))))
  (should-not (test-gtd-rules (format-time-string "* TOREVIEW [%Y-%m-%d %a]ok\n")))
  ;; Les descendants d'un TOREVIEW sont exclus de l'audit.
  (should-not (test-gtd-rules (format-time-string "* TOREVIEW [%Y-%m-%d %a]ok\n** TODO ignoré :inconnu:\n"))))

(ert-deftest gtd-audit/rendu-du-buffer-erreurs ()
  "Objectif : affichage dans *GTD-Error*.
Attendu   : mode gtd-audit-error-mode, ligne « |RULE-TODO-Planification| » cliquable ; « Aucune violation » pour un fichier conforme.
Pourquoi  : le rapport doit être lisible et naviguable comme l'agenda."
  (with-gtd
   (with-org-buffer (concat "* TODO a\nSCHEDULED: " (test-date 10) "\n")
     (gtd-audit-buffer)
     (with-current-buffer "*GTD-Error*"
       (should (eq major-mode 'gtd-audit-error-mode))
       (should (string-match-p "|RULE-TODO-Planification|" (buffer-string)))
       (goto-char (point-min))
       (should (button-at (point)))))
   (with-org-buffer "* Note\n"
     (gtd-audit-buffer)
     (with-current-buffer "*GTD-Error*"
       (should (string-match-p "Aucune violation" (buffer-string)))))))

;;;; Navigation dans *GTD-Error* : surbrillance et mise à jour

(defun test-gtd-ligne-surlignee ()
  "Texte de la ligne source en surbrillance, ou nil."
  (when (and (overlayp gtd-audit--overlay) (overlay-buffer gtd-audit--overlay))
    (with-current-buffer (overlay-buffer gtd-audit--overlay)
      (string-trim (buffer-substring-no-properties (overlay-start gtd-audit--overlay)
                                                   (overlay-end gtd-audit--overlay))))))

(defmacro with-gtd-error (contenu &rest corps)
  "Audite CONTENU, puis évalue CORPS dans *GTD-Error* affiché ; `source' = buffer audité."
  (declare (indent 1))
  `(with-gtd
    (with-org-buffer ,contenu
      (let ((source (current-buffer)))
        (ignore source)
        (save-window-excursion
          (gtd-audit-buffer)
          (switch-to-buffer "*GTD-Error*")
          (unwind-protect (progn ,@corps)
            (when (get-buffer "*GTD-Error*") (kill-buffer "*GTD-Error*"))))))))

(defun test-gtd-deux-erreurs ()
  (let ((date (concat "SCHEDULED: " (test-date 10) "\n")))
    (concat "* TODO un\n" date "* TODO deux\n" date)))

(ert-deftest gtd-audit/surbrillance-de-la-ligne-source ()
  "Objectif : surbrillance de la ligne en erreur dans le fichier source.
Attendu   : elle suit n et p, une seule ligne à la fois ; f la coupe puis la remet ; q, RET et la
            fermeture du buffer la retirent ; le fichier n'est pas modifié.
Pourquoi  : voir tout de suite quelle ligne corriger, sans laisser de trace."
  (with-gtd-error (test-gtd-deux-erreurs)
    (with-current-buffer source (set-buffer-modified-p nil))
    (run-hooks 'post-command-hook)
    (should (equal "* TODO un" (test-gtd-ligne-surlignee)))
    (gtd-audit-next-error)
    (should (equal "* TODO deux" (test-gtd-ligne-surlignee)))
    (gtd-audit-previous-error)
    (should (equal "* TODO un" (test-gtd-ligne-surlignee)))
    (with-current-buffer source
      (should (= 1 (length (seq-filter (lambda (o) (eq (overlay-get o 'face) 'gtd-audit-ligne-source))
                                       (overlays-in (point-min) (point-max))))))
      (should-not (buffer-modified-p)))
    (gtd-audit-toggle-follow)
    (should-not (test-gtd-ligne-surlignee))
    (gtd-audit-toggle-follow)
    (should (equal "* TODO un" (test-gtd-ligne-surlignee)))
    (save-window-excursion (gtd-audit-quit))
    (should-not (test-gtd-ligne-surlignee))
    (gtd-audit--follow)
    (save-window-excursion (push-button))
    (should-not (test-gtd-ligne-surlignee))
    ;; Retour dans *GTD-Error* sur la même erreur : la surbrillance revient.
    (with-current-buffer "*GTD-Error*" (gtd-audit--follow))
    (should (equal "* TODO un" (test-gtd-ligne-surlignee)))
    (kill-buffer "*GTD-Error*")
    (should-not (test-gtd-ligne-surlignee))))

(ert-deftest gtd-audit/r-met-a-jour-les-erreurs ()
  "Objectif : la touche r relance l'audit du fichier source.
Attendu   : une erreur corrigée (même non enregistrée) disparaît ; le curseur et la surbrillance passent à
            l'erreur restante ; à la fin « Aucune violation » ; le suivi coupé par f reste coupé.
Pourquoi  : corriger puis vérifier sans quitter *GTD-Error*."
  (with-gtd-error (test-gtd-deux-erreurs)
    (should (eq (key-binding (kbd "r")) 'gtd-audit-refresh))
    (gtd-audit-next-error)
    (with-current-buffer source
      (goto-char (point-min)) (search-forward "* TODO deux") (replace-match "* SOMEDAY deux" t)
      (forward-line 1) (delete-region (point) (point-max)))
    (call-interactively #'gtd-audit-refresh)
    (should (equal (buffer-name) "*GTD-Error*"))
    (should (= 1 (count-lines (point-min) (point-max))))
    (should (equal "* TODO un" (test-gtd-ligne-surlignee)))
    (gtd-audit-toggle-follow)
    (with-current-buffer source (erase-buffer) (insert "* Note\n"))
    (gtd-audit-refresh)
    (should (string-match-p "Aucune violation" (buffer-string)))
    (should-not gtd-audit--follow-enabled)
    (should-not (test-gtd-ligne-surlignee))))

(ert-deftest gtd-audit/r-fichier-ferme ()
  "Objectif : r alors que le fichier audité est fermé.
Attendu   : erreur utilisateur, liste conservée.
Pourquoi  : un message clair vaut mieux qu'une erreur interne."
  (with-gtd-error (test-gtd-deux-erreurs)
    (let ((ferme (generate-new-buffer "ferme")))
      (kill-buffer ferme)
      (setq-local gtd-audit--source-buffer ferme)
      (should-error (gtd-audit-refresh) :type 'user-error)
      (should (= 2 (count-lines (point-min) (point-max)))))))

(ert-deftest gtd-audit/refuse-hors-org ()
  "Objectif : audit lancé hors d'un buffer Org.
Attendu   : erreur utilisateur.
Pourquoi  : l'audit n'a de sens que sur un fichier Org."
  (with-temp-buffer (should-error (gtd-audit-buffer) :type 'user-error)))

(ert-deftest gtd-audit/mode-mineur ()
  "Objectif : gtd-audit-mode ajoute et retire le hook de sauvegarde.
Attendu   : hook présent quand le mode est actif, absent après désactivation.
Pourquoi  : le mode existe (audit après sauvegarde) même s'il n'est pas activé par défaut."
  (with-gtd
   (gtd-audit-mode 1)
   (should (memq 'gtd-audit--after-save after-save-hook))
   (gtd-audit-mode -1)
   (should-not (memq 'gtd-audit--after-save after-save-hook))))

;;;; RULE-PROJECT-Deadline

(defun test-gtd-projet (planif)
  (concat "* PROJET P\n" planif "** OBJECTIF But\ncorps\n** NEXT Agir\n"))

(ert-deftest gtd-audit/projet-deadline ()
  "Objectif : RULE-PROJECT-Deadline sur tous les cas de date.
Attendu   : violation sans DEADLINE, avec seulement une SCHEDULED, ou avec une DEADLINE passée ; conforme avec une DEADLINE aujourd'hui ou future.
Pourquoi  : la DEADLINE d'un PROJET doit être dans la semaine courante ou plus tard."
  (should (member "RULE-PROJECT-Deadline" (test-gtd-rules (test-gtd-projet ""))))
  (should (member "RULE-PROJECT-Deadline"
                  (test-gtd-rules (test-gtd-projet (concat "SCHEDULED: " (test-date 10) "\n")))))
  (should (member "RULE-PROJECT-Deadline"
                  (test-gtd-rules (test-gtd-projet (concat "DEADLINE: " (test-date -8) "\n")))))
  ;; DateCurrentWeek (aujourd'hui) et DateFutur sont conformes
  (should-not (test-gtd-rules (test-gtd-projet (concat "DEADLINE: " (test-date 0) "\n"))))
  (should-not (test-gtd-rules (test-gtd-projet (concat "DEADLINE: " (test-date 40) "\n")))))

(ert-deftest gtd-audit/projet-deadline-seulement-sur-projet ()
  "Objectif : un projet passé à DONE.
Attendu   : pas de violation RULE-PROJECT-Deadline.
Pourquoi  : un DONE n'est plus un PROJET (décision du 2026-12-06)."
  ;; Un projet passé à DONE n'est plus un PROJET : la règle ne s'applique plus.
  (should-not (member "RULE-PROJECT-Deadline" (test-gtd-rules "* DONE Ancien projet\n"))))

;;;; RULE-HABIT-ScheduledAvecRepetition : SCHEDULED ou DEADLINE

(ert-deftest gtd-audit/habit-deadline-avec-repeteur ()
  "Objectif : répéteur sur SCHEDULED ou DEADLINE.
Attendu   : DEADLINE +3m et SCHEDULED ++1w conformes ; DEADLINE sans répéteur ou HABIT sans date : violation.
Pourquoi  : BasicRule accepte SCHEDULED ou DEADLINE, pourvu qu'il y ait un répéteur."
  (should-not (test-gtd-rules (concat "* HABIT a\nDEADLINE: " (test-date-repetee 30 "+3m") "\n")))
  (should-not (test-gtd-rules (concat "* HABIT a\nSCHEDULED: " (test-date-repetee 0 "++1w") "\n")))
  (should (member "RULE-HABIT-ScheduledAvecRepetition"
                  (test-gtd-rules (concat "* HABIT a\nDEADLINE: " (test-date 30) "\n"))))
  (should (member "RULE-HABIT-ScheduledAvecRepetition" (test-gtd-rules "* HABIT a\n"))))

;;;; RULE-AREA-ChildrenAutorises

(defun test-gtd-area (enfant)
  (concat "* AREA Domaine\n** OBJECTIF O\ncorps\n" enfant))

(ert-deftest gtd-audit/area-children-autorises ()
  "Objectif : enfants autorisés sous une AREA.
Attendu   : HABIT, PROJET complet, AREA (avec OBJECTIF), NEXT, WAITING, DELEGATED et TODELEGATE : aucune violation.
Pourquoi  : une action isolée et clarifiée peut appartenir à un domaine sans projet (ADR-0017)."
  (should-not (test-gtd-rules (test-gtd-area "** NEXT a\n")))
  (dolist (mot '("WAITING" "DELEGATED" "TODELEGATE"))
    (should-not (test-gtd-rules
                 (test-gtd-area (concat "** " mot " a :@Bob:\nSCHEDULED: " (test-date 10) "\n")))))
  (should-not (test-gtd-rules (test-gtd-area (concat "** HABIT h\nSCHEDULED: " (test-date-repetee 0 "+1w") "\n"))))
  (should-not (test-gtd-rules
               (test-gtd-area (concat "** PROJET P\nDEADLINE: " (test-date 30)
                                      "\n*** OBJECTIF B\ncorps\n*** NEXT a\n"))))
  (should-not (test-gtd-rules (test-gtd-area "** AREA Sous-domaine\n*** OBJECTIF S\ncorps\n"))))

(ert-deftest gtd-audit/area-children-interdits ()
  "Objectif : enfants interdits sous une AREA.
Attendu   : TODO, SOMEDAY, DONE, titre sans mot-clé et TOREVIEW : chacun déclenche RULE-AREA-ChildrenAutorises.
Pourquoi  : seuls OBJECTIF, HABIT, AREA, PROJET et les actions isolées clarifiées sont permis directement sous une AREA."
  (dolist (enfant (list "** TODO a\n" "** SOMEDAY a\n" "** DONE fini\n"
                        "** Note sans mot-cle\n"
                        (concat "** TOREVIEW " (format-time-string "[%Y-%m-%d %a]") "R\n")))
    (should (member "RULE-AREA-ChildrenAutorises" (test-gtd-rules (test-gtd-area enfant))))))

(ert-deftest gtd-audit/area-children-directs-seulement ()
  "Objectif : portée de la règle AREA.
Attendu   : une SOMEDAY dans un PROJET sous l'AREA est permise ; une AREA sous un TOREVIEW n'est pas contrôlée.
Pourquoi  : la règle porte sur les enfants directs, et l'ExclusionToReview est prioritaire."
  ;; Une SOMEDAY sous un PROJET lui-même sous une AREA est permise.
  (should-not (member "RULE-AREA-ChildrenAutorises"
                      (test-gtd-rules (test-gtd-area (concat "** PROJET P\nDEADLINE: " (test-date 30)
                                                             "\n*** OBJECTIF B\ncorps\n*** SOMEDAY a\n")))))
  ;; Sous un TOREVIEW (exclusion prioritaire), rien n'est contrôlé.
  (should-not (member "RULE-AREA-ChildrenAutorises"
                      (test-gtd-rules (concat "* TOREVIEW " (format-time-string "[%Y-%m-%d %a]")
                                              "R\n** AREA A\n*** TODO x\n")))))

(ert-deftest gtd-audit/area-violation-pointe-sur-l-enfant ()
  "Objectif : ligne indiquée par la violation AREA.
Attendu   : la violation pointe sur la ligne 4 (le TODO fautif) et cite « TODO ».
Pourquoi  : on doit arriver directement sur l'élément à déplacer."
  (with-org-buffer (test-gtd-area "** TODO fautif\n")
    (let ((v (cl-find "RULE-AREA-ChildrenAutorises" (gtd-audit-buffer) :key #'cadr :test #'equal)))
      (should v)
      (should (= 4 (line-number-at-pos (car v))))
      (should (string-match-p "TODO" (nth 2 v))))))

;;;; RULE-AREA-ActionSansChildren

(ert-deftest gtd-audit/area-action-sans-children ()
  "Objectif : une ActionArea n'a pas d'enfant avec TodoKeyword.
Attendu   : violation sur la ligne 4 (l'action) pour NEXT, WAITING, DELEGATED et TODELEGATE avec une étape,
            même terminée ; rien pour une note sans mot-clé, ni sous un PROJET.
Pourquoi  : une action en plusieurs étapes est un PROJET déguisé (ADR-0017)."
  (dolist (mot '("NEXT" "WAITING" "DELEGATED" "TODELEGATE"))
    (dolist (etape '("NEXT" "DONE"))
      (ert-info ((concat mot " > " etape))
        (with-org-buffer (test-gtd-area (concat "** " mot " a\n*** " etape " etape\n"))
          (let ((v (cl-find "RULE-AREA-ActionSansChildren" (gtd-audit-buffer) :key #'cadr :test #'equal)))
            (should v)
            (should (= 4 (line-number-at-pos (car v)))))))))
  (should-not (test-gtd-rules (test-gtd-area "** NEXT a\n*** Une note\n")))
  (should-not (test-gtd-rules
               (test-gtd-area (concat "** PROJET P\nDEADLINE: " (test-date 30)
                                      "\n*** OBJECTIF B\ncorps\n*** NEXT a\n**** NEXT etape\n")))))

