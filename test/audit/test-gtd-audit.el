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
  (with-gtd
   (should (= 3 (length my-variable-all-tag)))
   (should (equal (car my-variable-all-tag) '("@Bob" "bob@x.com" "personne" nil)))
   (should-not gtd-audit--csv-error)
   (should (equal (sort (gtd-audit--known-tags) #'string<)
                  '("@Alice" "@Bob" "Alice" "Bob" "projet1")))
   (should (gtd-audit--actor-p "@Bob"))
   (should-not (gtd-audit--actor-p "projet1"))))

(ert-deftest gtd-audit/csv-absent ()
  (let ((org-directory (make-temp-file "vide-" t)) gtd-audit--csv-error)
    (should-not (gtd-audit-load-tags))
    (should (string-match-p "Cannot read" gtd-audit--csv-error))))

(ert-deftest gtd-audit/semaine ()
  (let ((w (gtd-audit--week)))
    (should (= 1 (decoded-time-weekday (decode-time (car w)))))
    (should (gtd-audit--this-week-p (format-time-string "<%Y-%m-%d>") w))
    (should (gtd-audit--future-p (test-date 8) w))
    (should-not (gtd-audit--future-p (test-date -8) w))))

(ert-deftest gtd-audit/projet-conforme ()
  (should-not (test-gtd-rules
               (concat "* PROJET Projet :projet1:\n** OBJECTIF But\nUn corps.\n"
                       "** NEXT Agir\nSCHEDULED: " (test-date 10) "\n"))))

(ert-deftest gtd-audit/projet-sans-objectif-ni-action ()
  (let ((r (test-gtd-rules "* PROJET P\n** Note\n")))
    (should (member "RULE-PROJECT-ObjectifUniqueEnPremier" r))
    (should (member "RULE-HABIT-ProjetPasUniquementHabit" r))))

(ert-deftest gtd-audit/area-objectif-pas-en-premier ()
  (should (member "RULE-AREA-ObjectifUniqueEnPremier"
                  (test-gtd-rules "* AREA A\n** Note\n** OBJECTIF O\ncorps\n"))))

(ert-deftest gtd-audit/objectif ()
  (let ((r (test-gtd-rules (concat "* OBJECTIF O\nSCHEDULED: " (test-date 3)
                                   "\n:PROPERTIES:\n:ID: x\n:END:\n** Enfant\n"))))
    (should (member "RULE-OBJECTIF-CorpsNonVide" r))
    (should (member "RULE-OBJECTIF-SansPlanification" r))
    (should (member "RULE-OBJECTIF-SansChildren" r))))

(ert-deftest gtd-audit/tag-non-declare ()
  (should (member "RULE-TAG-TagDeclareDansListe" (test-gtd-rules "* Note :inconnu:\n")))
  (should-not (test-gtd-rules "* Note :Bob:\n")))

(ert-deftest gtd-audit/next-et-todo ()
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
  (let ((r (test-gtd-rules "* WAITING a\n")))
    (should (member "RULE-WAITING-TagActeurUnique" r))
    (should (member "RULE-WAITING-PlanificationObligatoire" r)))
  (should (member "RULE-DELEGATED-TagActeurUnique"
                  (test-gtd-rules (concat "* DELEGATED a :@Bob:@Alice:\nDEADLINE: " (test-date 2) "\n"))))
  ;; Acteur hérité du parent.
  (should-not (test-gtd-rules (concat "* Dossier :@Bob:\n** WAITING a\nSCHEDULED: " (test-date 2) "\n"))))

(ert-deftest gtd-audit/someday-et-habit ()
  (should (member "RULE-SOMEDAY-SansPlanification"
                  (test-gtd-rules (concat "* SOMEDAY a\nSCHEDULED: " (test-date 2) "\n"))))
  (should (member "RULE-HABIT-ScheduledAvecRepetition"
                  (test-gtd-rules (concat "* HABIT a\nSCHEDULED: " (test-date 2) "\n"))))
  (should-not (test-gtd-rules "* HABIT a\nSCHEDULED: <2026-01-05 Mon .+1d>\n")))

(ert-deftest gtd-audit/toreview ()
  (should (member "RULE-TOREVIEW-Format" (test-gtd-rules "* TOREVIEW sans date\n")))
  (should (member "RULE-TOREVIEW-DateReview" (test-gtd-rules "* TOREVIEW [2000-01-03 Mon]vieux\n")))
  (should-not (test-gtd-rules (format-time-string "* TOREVIEW [%Y-%m-%d %a]ok\n")))
  ;; Les descendants d'un TOREVIEW sont exclus de l'audit.
  (should-not (test-gtd-rules (format-time-string "* TOREVIEW [%Y-%m-%d %a]ok\n** TODO ignoré :inconnu:\n"))))

(ert-deftest gtd-audit/rendu-du-buffer-erreurs ()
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

(ert-deftest gtd-audit/refuse-hors-org ()
  (with-temp-buffer (should-error (gtd-audit-buffer) :type 'user-error)))

(ert-deftest gtd-audit/mode-mineur ()
  (with-gtd
   (gtd-audit-mode 1)
   (should (memq 'gtd-audit--after-save after-save-hook))
   (gtd-audit-mode -1)
   (should-not (memq 'gtd-audit--after-save after-save-hook))))
