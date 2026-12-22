;;; my-schedweek.el --- SCHEDWEEK: comme SCHEDULED:, sans le week-end -*- lexical-binding: t; -*-

;;   * HABIT Relire les alertes
;;   SCHEDWEEK: <2026-12-25 ven. +1d>
;;
;; La ligne SCHEDWEEK: suffit (aucune propriété).  Org la lit partout comme un
;; SCHEDULED: (agenda, retards, vues personnalisées, audit, MCP).  À chaque DONE,
;; la date avance selon le répéteur ; si elle tombe un samedi ou un dimanche,
;; elle est repoussée au lundi.
;;
;; Org n'a pas de mot-clé de planification configurable.  Ce module :
;;  1. ajoute SCHEDWEEK aux motifs (regexps) d'Org et d'org-element ;
;;  2. complète les trois fonctions qui comparent le mot-clé « SCHEDULED: » en dur ;
;;  3. repousse la date au lundi après une répétition.
;; Il dépend donc de détails internes d'Org (vérifié avec Org 9.6 et 9.7).
;; Les tests signalent une version d'Org qui casserait cet ajout.

(require 'org)
(require 'org-element)
(require 'gtd-modele)

(defconst schedweek-mot-cle "SCHEDWEEK:" "Mot-clé de planification des jours ouvrés.")

(defconst schedweek--ligne-re
  (concat "^[ \t]*\\(?:\\(?:CLOSED\\|DEADLINE\\|SCHEDULED\\):[ \t]*[[<][^]>\n]*[]>][ \t]*\\)*"
          "SCHEDWEEK:[ \t]*\\(<[^>\n]+>\\)")
  "Ligne de planification contenant SCHEDWEEK ; groupe 1 : la date.")

;;;; 1. Motifs d'Org

(defconst schedweek--motifs
  '(org-planning-line-re org-scheduled-regexp org-scheduled-time-regexp
    org-scheduled-time-hour-regexp org-keyword-time-regexp
    org-keyword-time-not-clock-regexp
    org-element-planning-keywords-re org-element-planning-line-re)
  "Regexps d'Org qui reconnaissent SCHEDULED et doivent aussi reconnaître SCHEDWEEK.")

(dolist (motif schedweek--motifs)
  (let ((valeur (and (boundp motif) (symbol-value motif))))
    (cond ((not (stringp valeur)))
          ((string-match-p "WEEK" valeur))     ; déjà fait (rechargement)
          ((string-match-p "SCHEDULED" valeur)
           (set motif (string-replace "SCHEDULED" "SCHED\\(?:ULED\\|WEEK\\)" valeur))))))

(add-to-list 'org-all-time-keywords "SCHEDWEEK")

(defun schedweek--couleur ()
  "Colore SCHEDWEEK: comme SCHEDULED:."
  (add-to-list 'org-font-lock-extra-keywords
               '("\\<SCHEDWEEK:" (0 'org-special-keyword t)) t))
(add-hook 'org-font-lock-set-keywords-hook #'schedweek--couleur)

;;;; 2. Lecture et suppression de la date

(defun schedweek--date ()
  "Date SCHEDWEEK de l'entrée au point (chaîne « <…> »), ou nil."
  (save-excursion
    (save-match-data
      (when (or (org-at-heading-p) (ignore-errors (org-back-to-heading t)))
        (forward-line)
        (let ((case-fold-search nil))
          (when (looking-at schedweek--ligne-re) (match-string-no-properties 1)))))))

(defun schedweek--proprietes (fonction &optional pom which)
  "Autour de `org-entry-properties' : SCHEDWEEK renseigne la propriété SCHEDULED."
  (let ((props (funcall fonction pom which)))
    (if (or (assoc "SCHEDULED" props)
            (not (or (memq which '(nil all special)) (equal which "SCHEDULED"))))
        props
      (let ((date (org-with-point-at pom (schedweek--date))))
        (if date (cons (cons "SCHEDULED" date) props) props)))))
(advice-add 'org-entry-properties :around #'schedweek--proprietes)

(defun schedweek--dates-du-titre (fonction &rest args)
  "Autour de `org-element--get-time-properties' : range SCHEDWEEK dans :scheduled.
Sans cela, org-element prend tout mot-clé inconnu pour CLOSED."
  (let ((plist (apply fonction args))
        (debut (save-excursion (forward-line) (point))))
    (save-excursion
      (goto-char debut)
      (let ((case-fold-search nil))
        (when (looking-at schedweek--ligne-re)
          (goto-char (match-beginning 1))
          (setq plist (plist-put plist :scheduled (org-element-timestamp-parser)))
          (goto-char debut)
          (setq plist (plist-put plist :closed
                                 (when (re-search-forward "\\<CLOSED: *" (line-end-position) t)
                                   (org-element-timestamp-parser)))))))
    plist))
(advice-add 'org-element--get-time-properties :around #'schedweek--dates-du-titre)

(defun schedweek--supprimer-date (fonction mot-cle)
  "Autour de `org-remove-timestamp-with-keyword' : C-u C-c C-s retire aussi SCHEDWEEK."
  (funcall fonction mot-cle)
  (when (equal mot-cle org-scheduled-string)
    (funcall fonction schedweek-mot-cle)))
(advice-add 'org-remove-timestamp-with-keyword :around #'schedweek--supprimer-date)

;;;; 3. Répétition

(defun schedweek--decalage (temps)
  "Nombre de jours à ajouter à TEMPS pour quitter le week-end (0, 1 ou 2)."
  (pcase (nth 6 (decode-time temps)) (6 2) (0 1) (_ 0)))

(defun schedweek-reporter-weekend ()
  "Repousse au lundi la date SCHEDWEEK de l'entrée si elle tombe le week-end."
  (let ((date (schedweek--date)))
    (when date
      (let ((jours (schedweek--decalage (org-time-string-to-time date))))
        (when (> jours 0)
          (save-excursion
            (org-back-to-heading t)
            (forward-line)
            (looking-at schedweek--ligne-re)
            (goto-char (1+ (match-beginning 1)))
            (org-timestamp-change jours 'day)))))))
(add-hook 'org-todo-repeat-hook #'schedweek-reporter-weekend)

(defun schedweek--etat-apres-done (fonction &rest args)
  "Autour de `org-auto-repeat-maybe' : une action SCHEDWEEK retrouve son état.
Org reviendrait sinon au premier mot-clé de #+TODO: (AREA).  Si l'état précédent
n'est pas une action (passage par TOREVIEW avec C-c C-t), l'état est HABIT."
  (if (schedweek--date)
      (let ((org-todo-repeat-to-state
             (if (member org-last-state gtd-modele-heading-suivi) org-last-state "HABIT")))
        (apply fonction args))
    (apply fonction args)))
(advice-add 'org-auto-repeat-maybe :around #'schedweek--etat-apres-done)

;;;; Agenda : pas de répétition affichée les samedis et dimanches à venir

(defun schedweek--sans-weekend (lignes)
  "LIGNES d'agenda sans les répétitions SCHEDWEEK futures du week-end."
  (seq-remove
   (lambda (ligne)
     (let ((jour (get-text-property 0 'date ligne))
           (m (get-text-property 0 'org-hd-marker ligne)))
       (and (consp jour) m
            (memq (calendar-day-of-week jour) '(0 6))
            (> (calendar-absolute-from-gregorian jour) (org-today))
            (org-with-point-at m (schedweek--date)))))
   lignes))
(with-eval-after-load 'org-agenda
  (advice-add 'org-agenda-get-scheduled :filter-return #'schedweek--sans-weekend))

;;;; Changer la date avec C-c C-s

(defun schedweek--remettre-mot-cle ()
  "Dans la planification de l'entrée au point, remplace SCHEDULED: par SCHEDWEEK:."
  (save-excursion
    (org-back-to-heading t)
    (forward-line)
    (when (re-search-forward "\\<SCHEDULED:" (line-end-position) t)
      (replace-match schedweek-mot-cle t t)))
  (schedweek-reporter-weekend))

(defun schedweek--garder-mot-cle (fonction arg type &rest args)
  "Autour de `org--deadline-or-schedule' : une ligne SCHEDWEEK le reste.
Org écrit toujours SCHEDULED: ; il conserve le répéteur et propose l'heure actuelle à la saisie.
Vaut aussi pour l'agenda et pour une région.  C-u C-c C-s supprime toujours la date."
  (let ((schedweek (and (eq type 'scheduled) (schedweek--date))))
    (prog1 (apply fonction arg type args)
      (when (and schedweek (not (equal arg '(4))))
        (schedweek--remettre-mot-cle)))))
(advice-add 'org--deadline-or-schedule :around #'schedweek--garder-mot-cle)

;;;; Commande

(defun schedweek ()
  "Écrit « SCHEDWEEK: <date +1d> » sur l'action au point (fichier Org ou agenda).
Remplace un SCHEDULED ou un SCHEDWEEK existant.  La ligne peut aussi être tapée à la main."
  (interactive)
  (let ((marqueur (if (derived-mode-p 'org-agenda-mode)
                      (or (org-get-at-bol 'org-hd-marker)
                          (user-error "Pas d'action sur cette ligne"))
                    (point-marker)))
        (date (org-read-date nil nil nil "SCHEDWEEK, à partir du")))
    (with-current-buffer (marker-buffer marqueur)
      (org-with-wide-buffer
       (goto-char marqueur)
       (org-back-to-heading t)
       (let ((org-log-reschedule nil))
         (when (org-entry-get nil "SCHEDULED") (org-schedule '(4))) ; retire l'ancien répéteur
         (org-schedule nil date))
       (forward-line)
       (re-search-forward "\\<SCHEDULED: *<\\([^>]+\\)>" (line-end-position))
       (goto-char (match-end 1))
       (insert " +1d")
       (schedweek--remettre-mot-cle)
       (message "SCHEDWEEK : %s" (schedweek--date))))))

(provide 'my-schedweek)
;;; my-schedweek.el ends here
