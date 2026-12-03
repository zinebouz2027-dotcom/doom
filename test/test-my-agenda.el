;;; test-my-agenda.el -*- lexical-binding: t; -*-
(require 'test-helper)

(ert-deftest my-agenda/date-est-un-dimanche-futur ()
  (dolist (n '(0 1 4))
    (let* ((s (my/agenda-date n))
           (time (org-time-string-to-time s))
           (ecart (/ (float-time (time-subtract time (current-time))) 86400)))
      (should (string-match-p "\\`[0-9]\\{4\\}-[0-9]\\{2\\}-[0-9]\\{2\\}\\'" s))
      (should (= 0 (decoded-time-weekday (decode-time time))))
      (should (< (+ (* 7 n) -1) ecart (+ (* 7 n) 8))))))

(ert-deftest my-agenda/commandes-definies ()
  (dolist (k '("ep" "ea" "et" "ec" "ew" "ed"))
    (should (assoc k org-agenda-custom-commands))))

(ert-deftest my-agenda/eisenhower-filtres-par-contexte ()
  (should (= 9 (length (my/agenda-eisenhower-blocks 'A))))
  (should (string-prefix-p "+@P-@Detente" (cadr (car (my/agenda-eisenhower-blocks 'P)))))
  (should (string-prefix-p "+@T-@Detente" (cadr (car (my/agenda-eisenhower-blocks 'T)))))
  (should (string-prefix-p "-@Detente" (cadr (car (my/agenda-eisenhower-blocks 'A))))))

(ert-deftest my-agenda/detente-quatre-blocs ()
  (let ((b (my/agenda-detente-priority "A")))
    (should (= 4 (length b)))
    (should (equal (cadr (car b)) "+@Detente+@10min+PRIORITY=\"A\""))))

(defconst test-agenda-projets
  (concat "* PROJET [#A] Projet A\n"
          "** NEXT Action due\nSCHEDULED: " (test-date -1) "\n"
          "** NEXT Action future\nSCHEDULED: " (test-date 10) "\n"
          "** NEXT Action sans date\n"
          "* PROJET [#C] Projet futur\n"
          "** NEXT Plus tard\nDEADLINE: " (test-date 20) "\n"
          "* PROJET [#B] Projet vide\n"
          "** Note\n"
          "* NEXT Orpheline\n"))

(ert-deftest my-agenda/priorite-heritee-du-projet ()
  (with-org-buffer test-agenda-projets
    (test-goto-heading "Projet A") (should (equal (my/agenda--prio-projet) "A"))
    (test-goto-heading "Action future") (should (equal (my/agenda--prio-projet) "A"))
    (test-goto-heading "Plus tard") (should (equal (my/agenda--prio-projet) "C"))
    (test-goto-heading "Orpheline") (should-not (my/agenda--prio-projet))))

(ert-deftest my-agenda/etat-action ()
  (with-org-buffer test-agenda-projets
    (test-goto-heading "Action due") (should (eq (my/agenda--etat-action) 'due))
    (test-goto-heading "Action future") (should (eq (my/agenda--etat-action) 'futur))
    (test-goto-heading "Action sans date") (should (eq (my/agenda--etat-action) 'sans-date))))

(ert-deftest my-agenda/bilan-projet ()
  (with-org-buffer test-agenda-projets
    (test-goto-heading "Projet A") (should (eq (my/agenda--bilan-projet) 'actif))
    (test-goto-heading "Projet futur") (should (eq (my/agenda--bilan-projet) 'futur))
    (test-goto-heading "Projet vide") (should (eq (my/agenda--bilan-projet) 'aucune))))

(ert-deftest my-agenda/skip-projets ()
  (with-org-buffer test-agenda-projets
    (test-goto-heading "Action due")
    (should-not (my/agenda-skip-projets '("A" "B")))
    (should (integerp (my/agenda-skip-projets '("C"))))
    (test-goto-heading "Plus tard")
    (should-not (my/agenda-skip-projets '("C")))))

(ert-deftest my-agenda/skip-actions-futures ()
  (with-org-buffer test-agenda-projets
    (test-goto-heading "Action due") (should-not (my/agenda-skip-actions-futures))
    (test-goto-heading "Action future") (should (integerp (my/agenda-skip-actions-futures)))
    (test-goto-heading "Action sans date")
    (let ((my/agenda-actions-sans-date t)) (should-not (my/agenda-skip-actions-futures)))
    (let ((my/agenda-actions-sans-date nil)) (should (my/agenda-skip-actions-futures)))
    (test-goto-heading "Projet futur") (should (my/agenda-skip-actions-futures))
    (test-goto-heading "Projet A") (should-not (my/agenda-skip-actions-futures))))

(ert-deftest my-agenda/suppression-blocs-vides ()
  (let* ((org-agenda-compact-blocks nil)
         (sep (make-string 20 org-agenda-block-separator)))
    (with-temp-buffer
      (insert "Bloc vide\n" sep "\nBloc plein\n  item\n" sep "\nDernier vide\n")
      (org-agenda-delete-empty-blocks)
      (should (equal (buffer-string) (concat "Bloc plein\n  item\n")))
      (should buffer-read-only))))

(ert-deftest my-agenda/hooks-finalisation ()
  (should (memq 'org-agenda-delete-empty-blocks org-agenda-finalize-hook))
  (should (memq 'my/agenda-colorer-projets org-agenda-finalize-hook)))
