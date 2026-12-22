;;; test-my-schedweek.el -*- lexical-binding: t; -*-

(require 'test-helper)

(defmacro with-action (texte &rest corps)
  "CORPS sur le premier titre d'un buffer Org contenant TEXTE."
  (declare (indent 1))
  `(with-temp-buffer
     (insert "#+TODO: AREA PROJET NEXT HABIT TOREVIEW | DONE\n" ,texte)
     (let ((org-log-done nil) (org-log-repeat nil) (org-inhibit-startup t))
       (org-mode)
       (goto-char (point-min)) (re-search-forward "^\\*") (beginning-of-line)
       ,@corps)))

(defun test-schedweek (date)
  (cl-letf (((symbol-function 'org-read-date) (lambda (&rest _) date)))
    (schedweek)))

(defun test-schedweek-jour ()
  (let ((s (org-entry-get nil "SCHEDULED")))
    (list (substring s 1 11) (and (string-match "[.+]*\\+[0-9]+d" s) (match-string 0 s)))))

(ert-deftest my-schedweek/exemples ()
  "Objectif : date suivante après DONE (exemples/schedweek.org).
Attendu   : une ligne du tableau = une action posée avec schedweek, puis passée à DONE.
Pourquoi  : une habitude de travail ne doit pas tomber le week-end."
  (let ((lignes (with-temp-buffer
                  (insert-file-contents (expand-file-name "test/pilotage/exemples/schedweek.org" test-root))
                  (org-mode)
                  (re-search-forward "^| date choisie")
                  (cddr (org-table-to-lisp)))))
    (should (>= (length lignes) 5))
    (dolist (l lignes)
      (ert-info ((nth 0 l))
        (with-action "* HABIT Relire\n"
          (test-schedweek (nth 0 l))
          (should (equal (list (nth 1 l) "+1d") (test-schedweek-jour)))
          (org-todo "DONE")
          (should (equal (list (nth 2 l) "+1d") (test-schedweek-jour)))
          (should (equal "HABIT" (org-get-todo-state))))))))

(ert-deftest my-schedweek/heure-conservee ()
  "Objectif : SCHEDULED avec une heure.
Attendu   : l'heure reste après le saut du week-end.
Pourquoi  : ne pas perdre un créneau."
  (with-action "* HABIT Relire\n"
    (test-schedweek "2026-12-25 09:00")
    (org-todo "DONE")
    (should (string-match-p "\\`<2026-12-28 .*09:00 \\+1d>\\'" (org-entry-get nil "SCHEDULED")))))

(ert-deftest my-schedweek/autres-actions-inchangees ()
  "Objectif : répétition sans SCHEDWEEK, et sous-action d'une entrée SCHEDWEEK.
Attendu   : +1d tombe toujours le samedi.
Pourquoi  : seules les actions choisies évitent le week-end."
  (with-action "* HABIT Marcher\nSCHEDULED: <2026-12-25 Fri +1d>\n"
    (org-todo "DONE")
    (should (equal "2026-12-26" (car (test-schedweek-jour)))))
  (with-action "* PROJET P\n:PROPERTIES:\n:SCHEDWEEK: t\n:END:\n** HABIT Marcher\nSCHEDULED: <2026-12-25 Fri +1d>\n"
    (re-search-forward "^\\*\\* ")
    (org-todo "DONE")
    (should (equal "2026-12-26" (car (test-schedweek-jour))))))

(ert-deftest my-schedweek/remplacer-et-retirer ()
  "Objectif : schedweek sur une action déjà planifiée, puis C-u schedweek.
Attendu   : un seul SCHEDULED et un seul répéteur ; ensuite SCHEDWEEK disparaît, la date reste.
Pourquoi  : changer d'avis sans nettoyer à la main."
  (with-action "* HABIT Relire\nSCHEDULED: <2026-12-01 Tue +1w>\n"
    (test-schedweek "2026-12-22")
    (should (= 1 (how-many "SCHEDULED:" (point-min) (point-max))))
    (should-not (string-match-p "1w" (org-entry-get nil "SCHEDULED")))
    (schedweek '(4))
    (should-not (org-entry-get nil "SCHEDWEEK"))
    (should (equal '("2026-12-22" "+1d") (test-schedweek-jour)))))

(ert-deftest my-schedweek/refuse-hors-action ()
  "Objectif : schedweek sur un titre sans TodoKeyword ou terminé.
Attendu   : erreur claire, texte inchangé.
Pourquoi  : seule une action ouverte se répète."
  (dolist (titre '("* Note\n" "* DONE Fini\n"))
    (with-action titre
      (let ((avant (buffer-string)))
        (should-error (test-schedweek "2026-12-22") :type 'user-error)
        (should (equal avant (buffer-string)))))))

(ert-deftest my-schedweek/depuis-l-agenda ()
  "Objectif : M-x schedweek sur une ligne d'agenda (vue ec).
Attendu   : l'action est planifiée dans son fichier.
Pourquoi  : planifier sans ouvrir le fichier."
  (let* ((dir (make-temp-file "schedweek-" t))
         (src (test-write-file dir "src.org" "#+TODO: HABIT | DONE\n* HABIT [#A] Relire\n"))
         (org-agenda-files (list src)) (org-agenda-window-setup 'current-window) (org-agenda-sticky nil))
    (unwind-protect
        (save-window-excursion
          (org-agenda nil "ec")
          (goto-char (point-min)) (search-forward "Relire")
          (test-schedweek "2026-12-26")
          (with-current-buffer (get-file-buffer src)
            (goto-char (point-min)) (re-search-forward "^\\*")
            (should (equal '("2026-12-28" "+1d") (test-schedweek-jour)))))
      (when-let* ((b (get-file-buffer src))) (with-current-buffer b (set-buffer-modified-p nil)) (kill-buffer b))
      (delete-directory dir t))))
