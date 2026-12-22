;;; test-my-schedweek.el -*- lexical-binding: t; -*-
(require 'test-helper)
(unless (featurep 'my-schedweek) (test-load-module "pilotage/my-schedweek"))

(defconst test-sw-todo "#+TODO: AREA PROJET OBJECTIF NEXT TODO WAITING DELEGATED TODELEGATE SOMEDAY HABIT TOREVIEW | DONE\n")

(defmacro with-action (texte &rest corps)
  "CORPS sur le premier titre d'un buffer Org contenant TEXTE."
  (declare (indent 1))
  `(with-temp-buffer
     (insert test-sw-todo ,texte)
     (let ((org-log-done nil) (org-log-repeat nil) (org-inhibit-startup t))
       (org-mode)
       (goto-char (point-min)) (re-search-forward "^\\*") (beginning-of-line)
       ,@corps)))

(defun test-sw-entree () (buffer-substring-no-properties (point) (point-max)))

(defmacro with-agenda-sw (texte &rest corps)
  "CORPS avec TEXTE comme unique fichier d'agenda, `src'."
  (declare (indent 1))
  `(let* ((dir (make-temp-file "schedweek-" t))
          (src (test-write-file dir "src.org" (concat test-sw-todo ,texte)))
          (org-agenda-files (list src)) (org-agenda-window-setup 'current-window)
          (org-agenda-sticky nil) (org-log-repeat nil) (org-log-done nil))
     (unwind-protect (save-window-excursion ,@corps)
       (when-let* ((b (get-file-buffer src)))
         (with-current-buffer b (set-buffer-modified-p nil)) (kill-buffer b))
       (delete-directory dir t))))

(defun test-sw-agenda-texte () (buffer-substring-no-properties (point-min) (point-max)))

(ert-deftest my-schedweek/exemples ()
  "Objectif : date après DONE (exemples/schedweek.org).
Attendu   : une ligne du tableau = une action avec une ligne SCHEDWEEK, passée à DONE.
Pourquoi  : une habitude de travail ne doit pas tomber le week-end."
  (let ((lignes (with-temp-buffer
                  (insert-file-contents (expand-file-name "test/pilotage/exemples/schedweek.org" test-root))
                  (org-mode)
                  (re-search-forward "^| avant")
                  (cddr (org-table-to-lisp)))))
    (should (>= (length lignes) 5))
    (dolist (l lignes)
      (ert-info ((nth 0 l))
        (with-action (format "* HABIT Relire\nSCHEDWEEK: <%s>\n" (nth 0 l))
          (org-todo "DONE")
          (should (equal (format "* HABIT Relire\nSCHEDWEEK: <%s>\n" (nth 1 l))
                         (test-sw-entree))))))))

(ert-deftest my-schedweek/jour-en-francais ()
  "Objectif : date écrite avec un jour français (ven.).
Attendu   : ven. 25 → 28 décembre.
Pourquoi  : c'est l'écriture des fichiers de l'utilisateur."
  (with-action "* HABIT Relire\nSCHEDWEEK: <2026-12-25 ven. +1d>\n"
    (org-todo "DONE")
    (should (string-match-p "\\`\\* HABIT Relire\nSCHEDWEEK: <2026-12-28 [^>]+ \\+1d>\n\\'" (test-sw-entree)))))

(ert-deftest my-schedweek/scheduled-inchange ()
  "Objectif : SCHEDULED +1d ordinaire.
Attendu   : tombe toujours le samedi, et reste un SCHEDULED.
Pourquoi  : seules les lignes SCHEDWEEK évitent le week-end."
  (with-action "* HABIT Marcher\nSCHEDULED: <2026-12-25 Fri +1d>\n"
    (org-todo "DONE")
    (should (string-match-p "SCHEDULED: <2026-12-26 Sat \\+1d>" (test-sw-entree)))))

(ert-deftest my-schedweek/etat-apres-done ()
  "Objectif : mot-clé après DONE.
Attendu   : l'action retrouve son état ; en passant par TOREVIEW (C-c C-t), elle redevient HABIT.
Pourquoi  : Org la remettrait à AREA, premier mot-clé de #+TODO:."
  (with-action "* WAITING Relire\nSCHEDWEEK: <2026-12-22 Tue +1d>\n"
    (org-todo "DONE")
    (should (equal "WAITING" (org-get-todo-state))))
  (with-action "* HABIT Relire\nSCHEDWEEK: <2026-12-22 Tue +1d>\n"
    (org-todo "TOREVIEW") (org-todo "DONE")
    (should (equal "HABIT" (org-get-todo-state)))))

(ert-deftest my-schedweek/lu-comme-scheduled ()
  "Objectif : lecture de la ligne SCHEDWEEK par Org.
Attendu   : propriété SCHEDULED, org-element :scheduled (pas :closed), tiroir de propriétés reconnu.
Pourquoi  : l'agenda, l'audit, le MCP et org-roam (ID) en dépendent."
  (with-action "* HABIT Relire\nSCHEDWEEK: <2026-12-22 Tue +1d>\n:PROPERTIES:\n:ID: abc\n:END:\n"
    (should (equal "<2026-12-22 Tue +1d>" (org-entry-get nil "SCHEDULED")))
    (should (equal "<2026-12-22 Tue +1d>" (cdr (assoc "SCHEDULED" (org-entry-properties)))))
    (should (equal "abc" (org-entry-get nil "ID")))
    (let ((titre (org-element-at-point)))
      (should (equal "<2026-12-22 Tue +1d>"
                     (org-element-property :raw-value (org-element-property :scheduled titre))))
      (should-not (org-element-property :closed titre))
      (should (equal "abc" (org-element-property :ID titre)))))
  (with-action "* DONE Fini\nCLOSED: [2026-12-22 Tue 10:00] SCHEDWEEK: <2026-12-22 Tue>\n"
    (should (org-element-property :closed (org-element-at-point)))
    (should (org-element-property :scheduled (org-element-at-point))))
  (with-action "* HABIT Note\nTexte avec SCHEDWEEK: <2026-12-22 Tue>\n"
    (should-not (org-entry-get nil "SCHEDULED"))))

(ert-deftest my-schedweek/agenda ()
  "Objectif : vue quotidienne et vue ec.
Attendu   : « Scheduled » le jour même, « Sched. » en retard ; dans ec si [#A] et due, absente si future.
Pourquoi  : se comporter comme un SCHEDULED."
  (with-agenda-sw (concat "* HABIT [#A] Jour\nSCHEDWEEK: " (test-date-repetee 0 "+1d") "\n"
                          "* HABIT [#A] Retard\nSCHEDWEEK: " (test-date-repetee -3 "+1w") "\n"
                          "* HABIT [#A] Futur\nSCHEDWEEK: " (test-date-repetee 5 "+1w") "\n")
    (org-agenda-list nil nil 1)
    (should (string-match-p "Scheduled:.*Jour" (test-sw-agenda-texte)))
    (should (string-match-p "Sched\\. *[0-9]+x:.*Retard" (test-sw-agenda-texte)))
    (org-agenda nil "ec")
    (should (string-match-p "HABIT Jour" (test-sw-agenda-texte)))
    (should (string-match-p "HABIT Retard" (test-sw-agenda-texte)))
    (should-not (string-match-p "Futur" (test-sw-agenda-texte)))))

(ert-deftest my-schedweek/agenda-semaine-sans-weekend ()
  "Objectif : agenda d'une semaine à venir.
Attendu   : l'action SCHEDWEEK du lundi au vendredi seulement ; SCHEDULED aussi le week-end.
Pourquoi  : ne pas annoncer un travail le samedi."
  (let* ((vers-lundi (- 8 (string-to-number (format-time-string "%u")))) ; lundi prochain
         (lundi (substring (test-date vers-lundi) 1 11))
         (date (test-date-repetee vers-lundi "+1d"))
         (org-agenda-start-on-weekday nil) (org-agenda-show-future-repeats t))
    (with-agenda-sw (format "* HABIT Ouvre\nSCHEDWEEK: %s\n* HABIT Tous\nSCHEDULED: %s\n" date date)
      (org-agenda-list nil lundi 7)
      (should (= 5 (how-many "HABIT Ouvre" (point-min) (point-max))))
      (should (= 7 (how-many "HABIT Tous" (point-min) (point-max)))))))

(ert-deftest my-schedweek/audit ()
  "Objectif : AuditFormel d'un HABIT avec SCHEDWEEK.
Attendu   : conforme avec répéteur ; violation sans répéteur ; un OBJECTIF qui n'a que cette ligne reste vide.
Pourquoi  : RULE-HABIT-ScheduledAvecRepetition vaut aussi pour SCHEDWEEK."
  (cl-flet ((regles (texte)
              (with-action texte
                (gtd-audit-buffer)
                (with-current-buffer "*GTD-Error*" (buffer-string)))))
    (should-not (string-match-p "RULE-HABIT" (regles "* HABIT Relire\nSCHEDWEEK: <2026-12-22 Tue +1d>\n")))
    (should (string-match-p "RULE-HABIT-ScheduledAvecRepetition"
                            (regles "* HABIT Relire\nSCHEDWEEK: <2026-12-22 Tue>\n")))
    (should (string-match-p "RULE-OBJECTIF-CorpsNonVide"
                            (regles "* OBJECTIF But\nSCHEDWEEK: <2026-12-22 Tue>\n")))))

(ert-deftest my-schedweek/commande ()
  "Objectif : M-x schedweek.
Attendu   : une seule ligne SCHEDWEEK, sans propriété ; un samedi choisi devient lundi ; l'ancien SCHEDULED disparaît.
Pourquoi  : écrire la ligne sans se tromper de format."
  (cl-letf (((symbol-function 'org-read-date) (lambda (&rest _) "2026-12-26")))
    (with-action "* HABIT Relire\n"
      (schedweek)
      (should (equal "* HABIT Relire\nSCHEDWEEK: <2026-12-28 Mon +1d>\n" (test-sw-entree))))
    (dolist (mot '("SCHEDULED" "SCHEDWEEK"))
      (with-action (format "* HABIT Relire\n%s: <2026-12-01 Tue +1w>\n" mot)
        (schedweek)
        (should (equal "* HABIT Relire\nSCHEDWEEK: <2026-12-28 Mon +1d>\n" (test-sw-entree)))))))

(ert-deftest my-schedweek/commandes-d-org ()
  "Objectif : C-c C-s et C-u C-c C-s sur une ligne SCHEDWEEK.
Attendu   : C-c C-s change la date et garde SCHEDWEEK (exemples/schedweek-changer-date.org) ; C-u la supprime.
Pourquoi  : les commandes habituelles restent cohérentes."
  (let ((lignes (with-temp-buffer
                  (insert-file-contents
                   (expand-file-name "test/pilotage/exemples/schedweek-changer-date.org" test-root))
                  (org-mode)
                  (re-search-forward "^| avant")
                  (cddr (org-table-to-lisp)))))
    (should (>= (length lignes) 5))
    (dolist (l lignes)
      (ert-info ((format "%s / %s" (nth 0 l) (nth 1 l)))
        (with-action (format "* HABIT Relire\n%s\n" (nth 0 l))
          (org-schedule nil (nth 1 l))
          (should (equal (format "* HABIT Relire\n%s\n" (nth 2 l)) (test-sw-entree)))))))
  (with-action "* HABIT Relire\nSCHEDWEEK: <2026-12-22 Tue +1d>\n"
    (org-schedule '(4))
    (should-not (string-match-p "SCHED" (test-sw-entree)))))

(ert-deftest my-schedweek/motifs-d-org ()
  "Objectif : mots-clés ajoutés aux motifs internes d'Org.
Attendu   : chacun reconnaît SCHEDWEEK et toujours SCHEDULED.
Pourquoi  : prévenir si une nouvelle version d'Org change ces motifs."
  (dolist (m schedweek--motifs)
    (ert-info ((symbol-name m))
      (should (string-match-p (symbol-value m) "SCHEDWEEK: <2026-12-22 Tue 10:00>"))
      (should (string-match-p (symbol-value m) "SCHEDULED: <2026-12-22 Tue 10:00>")))))

(ert-deftest my-schedweek/changer-la-date-depuis-l-agenda ()
  "Objectif : C-c C-s sur une ligne d'agenda, avec une action SCHEDWEEK.
Attendu   : la ligne reste SCHEDWEEK dans le fichier, avec la nouvelle date.
Pourquoi  : replanifier depuis l'agenda ne doit pas perdre le saut du week-end."
  (with-agenda-sw (concat "* HABIT [#A] Relire\nSCHEDWEEK: " (test-date-repetee 0 "+1d") "\n")
    (org-agenda nil "ec")
    (goto-char (point-min)) (search-forward "Relire")
    (org-agenda-schedule nil "2026-12-24")
    (with-current-buffer (get-file-buffer src)
      (should (string-match-p "^SCHEDWEEK: <2026-12-24 Thu \\+1d>$" (buffer-string)))
      (should-not (string-match-p "SCHEDULED" (buffer-string))))))
