;;; test-gtd-audit-exemples.el --- Exemples conformes / non conformes par règle -*- lexical-binding: t; -*-
;; Chaque règle du DDD (docs/ddd/contextes/coeur/audit-gtd.org) a ses fichiers
;; d'exemple dans test/audit/exemples/ :
;;   rule-<MOTCLE>-<NN>-ok.org : AUCUNE violation attendue ;
;;   rule-<MOTCLE>-<NN>-ko.org : EXACTEMENT une violation, celle de la règle.
;; La date est figée au mercredi 2026-11-18 : SemaineCourante = 16 → 22/11/2026.
;; Les tags sont ceux de test/audit/exemples/allTag.csv.
(require 'test-helper)

(defconst test-exemples-dir (expand-file-name "test/audit/exemples/" test-root))

(defconst test-exemples-regles
  '(("TAG-01"        . "RULE-TAG-TagDeclareDansListe")
    ("AREA-01"       . "RULE-AREA-ObjectifUniqueEnPremier")
    ("AREA-02"       . "RULE-AREA-ChildrenAutorises")
    ("OBJECTIF-01"   . "RULE-OBJECTIF-CorpsNonVide")
    ("OBJECTIF-02"   . "RULE-OBJECTIF-SansPlanification")
    ("OBJECTIF-03"   . "RULE-OBJECTIF-SansChildren")
    ("PROJET-01"     . "RULE-PROJECT-ObjectifUniqueEnPremier")
    ("PROJET-02"     . "RULE-PROJECT-SansAreaEnfant")
    ("PROJET-03"     . "RULE-PROJECT-Deadline")
    ("PROJET-04"     . "RULE-PROJECT-AppartenanceAreaFacultative")
    ("PROJET-05"     . "RULE-HABIT-ProjetPasUniquementHabit")
    ("TODO-01"       . "RULE-TODO-Planification")
    ("NEXT-01"       . "RULE-NEXT-SansDate")
    ("NEXT-02"       . "RULE-NEXT-PlanificationFuturObligatoire")
    ("WAITING-01"    . "RULE-WAITING-TagActeurUnique")
    ("WAITING-02"    . "RULE-WAITING-PlanificationObligatoire")
    ("DELEGATED-01"  . "RULE-DELEGATED-TagActeurUnique")
    ("DELEGATED-02"  . "RULE-DELEGATED-PlanificationObligatoire")
    ("TODELEGATE-01" . "RULE-TODELEGATE-TagActeurUnique")
    ("TODELEGATE-02" . "RULE-TODELEGATE-PlanificationObligatoire")
    ("SOMEDAY-01"    . "RULE-SOMEDAY-SansPlanification")
    ("HABIT-01"      . "RULE-HABIT-ScheduledAvecRepetition")
    ("TOREVIEW-01"   . "RULE-TOREVIEW-Format")
    ("TOREVIEW-02"   . "RULE-TOREVIEW-DateReview")
    ("TOREVIEW-03"   . "RULE-TOREVIEW-BodyAucuneRegle")
    ("DONE-01"       . "RULE-DONE-AucuneRegle"))
  "Numéro d'exemple → règle du DDD.")

(defconst test-exemples-sans-ko
  '("RULE-PROJECT-AppartenanceAreaFacultative" "RULE-NEXT-SansDate"
    "RULE-TOREVIEW-BodyAucuneRegle" "RULE-DONE-AucuneRegle")
  "Règles « permissives » : elles n'ont qu'un exemple conforme.")

(defun test-exemples-violations (fichier)
  "Violations (RÈGLE . LIGNE) de FICHIER, date figée au 2026-11-18."
  (let ((org-directory test-exemples-dir)
        my-variable-all-tag gtd-audit--csv-error gtd-audit--csv-loaded)
    (cl-letf (((symbol-function 'current-time)
               (lambda () (encode-time 0 0 12 18 11 2026))))
      (gtd-audit-load-tags)
      (with-temp-buffer
        (insert-file-contents fichier)
        (org-mode)
        (mapcar (lambda (v) (cons (cadr v) (line-number-at-pos (car v))))
                (gtd-audit-buffer))))))

(defun test-exemples-fichiers ()
  (directory-files test-exemples-dir t "\\`rule-.*-\\(ok\\|ko\\)\\.org\\'"))

(defun test-exemples-cle (fichier)
  "« DELEGATED-01 » pour rule-DELEGATED-01-ko.org."
  (let ((nom (file-name-nondirectory fichier)))
    (string-match "\\`rule-\\(.*\\)-\\(ok\\|ko\\)\\.org\\'" nom)
    (match-string 1 nom)))

(ert-deftest gtd-audit-exemples/csv-des-exemples ()
  (let ((org-directory test-exemples-dir)
        my-variable-all-tag gtd-audit--csv-error gtd-audit--csv-loaded)
    (gtd-audit-load-tags)
    (should-not gtd-audit--csv-error)
    (should (gtd-audit--actor-p "@MarieDupont"))
    (should-not (gtd-audit--actor-p "Bureau"))))

(ert-deftest gtd-audit-exemples/chaque-fichier-est-repertorie ()
  (dolist (f (test-exemples-fichiers))
    (should (assoc (test-exemples-cle f) test-exemples-regles))))

(ert-deftest gtd-audit-exemples/conformes-sans-violation ()
  (dolist (f (directory-files test-exemples-dir t "-ok\\.org\\'"))
    (let ((v (test-exemples-violations f)))
      (ert-info ((format "%s → %S" (file-name-nondirectory f) v))
        (should-not v)))))

(ert-deftest gtd-audit-exemples/non-conformes-une-seule-violation-attendue ()
  (dolist (f (directory-files test-exemples-dir t "-ko\\.org\\'"))
    (let ((attendue (cdr (assoc (test-exemples-cle f) test-exemples-regles)))
          (v (test-exemples-violations f)))
      (ert-info ((format "%s : attendu %s, obtenu %S" (file-name-nondirectory f) attendue v))
        (should (= 1 (length v)))
        (should (equal (caar v) attendue))))))

(ert-deftest gtd-audit-exemples/chaque-regle-a-ses-exemples ()
  (dolist (paire test-exemples-regles)
    (let ((base (expand-file-name (format "rule-%s" (car paire)) test-exemples-dir)))
      (ert-info ((format "%s (%s)" (car paire) (cdr paire)))
        (should (file-exists-p (concat base "-ok.org")))
        (if (member (cdr paire) test-exemples-sans-ko)
            (should-not (file-exists-p (concat base "-ko.org")))
          (should (file-exists-p (concat base "-ko.org"))))))))

(ert-deftest gtd-audit-exemples/toutes-les-regles-codees-sont-couvertes ()
  "Chaque règle contrôlée par gtd-audit.el a un exemple non conforme."
  (let ((couvertes (mapcar #'cdr test-exemples-regles)))
    (dolist (r (split-string (gtd-audit-mcp-regles) "\n" t))
      (ert-info (r) (should (member r couvertes))))))
