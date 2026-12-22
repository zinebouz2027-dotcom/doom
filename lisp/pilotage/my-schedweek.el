;;; my-schedweek.el --- Répétition les jours ouvrés seulement -*- lexical-binding: t; -*-

;; M-x schedweek, sur une action (fichier Org ou agenda) : demande la date et écrit
;;
;;   * HABIT Relire les alertes
;;   SCHEDULED: <2026-12-25 ven. +1d>
;;   :PROPERTIES:
;;   :SCHEDWEEK: t
;;   :REPEAT_TO_STATE: HABIT
;;   :END:
;;
;; À chaque DONE, Org avance la date ; si elle tombe un samedi ou un dimanche,
;; elle est repoussée au lundi.  C-u M-x schedweek : retour à une répétition simple.
;;
;; SCHEDULED reste le mot-clé d'Org : une ligne « SCHEDWEEK: <…> » ne serait
;; reconnue ni par l'agenda (retards), ni par l'AuditFormel.

(require 'org)

(defvar schedweek-repeteur "+1d"
  "Répéteur écrit par `schedweek' : \"+1d\", \"++1d\" ou \".+1d\".")

(defun schedweek--decalage (temps)
  "Nombre de jours à ajouter à TEMPS pour quitter le week-end (0, 1 ou 2)."
  (pcase (nth 6 (decode-time temps)) (6 2) (0 1) (_ 0)))

(defun schedweek--fin-entree ()
  "Fin du titre courant, sans ses sous-titres."
  (save-excursion (outline-next-heading) (point)))

(defun schedweek-reporter-weekend ()
  "Si l'entrée a la propriété SCHEDWEEK, repousse au lundi un SCHEDULED de week-end."
  (when (org-entry-get nil "SCHEDWEEK")
    (save-excursion
      (org-back-to-heading t)
      (when (re-search-forward org-scheduled-time-regexp (schedweek--fin-entree) t)
        (let* ((debut (match-beginning 1))
               (jours (schedweek--decalage (org-time-string-to-time (match-string 1)))))
          (when (> jours 0)
            (goto-char (1+ debut))
            (org-timestamp-change jours 'day)))))))

(add-hook 'org-todo-repeat-hook #'schedweek-reporter-weekend)

(defun schedweek--poser (date)
  "Planifie l'entrée au point le DATE (chaîne), répétée les jours ouvrés."
  (org-back-to-heading t)
  (let ((etat (org-get-todo-state))
        (org-log-reschedule nil))
    (unless (and etat (not (member etat org-done-keywords)))
      (user-error "SCHEDWEEK : placez-vous sur une action ouverte (HABIT, NEXT…)"))
    (when (org-entry-get nil "SCHEDULED") (org-schedule '(4))) ; retire l'ancien répéteur
    (org-schedule nil date)
    (org-entry-put nil "SCHEDWEEK" "t")
    ;; Sans elle, Org reviendrait après DONE au premier mot-clé de #+TODO: (AREA).
    (org-entry-put nil "REPEAT_TO_STATE" etat)
    (save-excursion
      (re-search-forward org-scheduled-time-regexp (schedweek--fin-entree))
      (goto-char (1- (match-end 0)))
      (insert " " schedweek-repeteur))
    (schedweek-reporter-weekend)
    (message "SCHEDWEEK : %s" (org-entry-get nil "SCHEDULED"))))

(defun schedweek--retirer ()
  "Retire SCHEDWEEK de l'entrée au point ; SCHEDULED et son répéteur restent."
  (org-back-to-heading t)
  (org-entry-delete nil "SCHEDWEEK")
  (message "SCHEDWEEK retiré : la répétition n'évite plus le week-end"))

(defun schedweek (&optional retirer)
  "Planifie l'action au point, répétée du lundi au vendredi.
Fonctionne dans un fichier Org et dans l'agenda.
Avec C-u (RETIRER) : retire seulement le saut du week-end."
  (interactive "P")
  (let ((date (unless retirer (org-read-date nil nil nil "SCHEDWEEK, à partir du")))
        (marqueur (if (derived-mode-p 'org-agenda-mode)
                      (or (org-get-at-bol 'org-hd-marker)
                          (user-error "Pas d'action sur cette ligne"))
                    (point-marker))))
    (with-current-buffer (marker-buffer marqueur)
      (org-with-wide-buffer
       (goto-char marqueur)
       (if retirer (schedweek--retirer) (schedweek--poser date))))))

(provide 'my-schedweek)
;;; my-schedweek.el ends here
