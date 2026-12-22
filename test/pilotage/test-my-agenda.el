;;; test-my-agenda.el -*- lexical-binding: t; -*-
(require 'test-helper)

(ert-deftest my-agenda/date-est-un-dimanche-futur ()
  "Objectif : my/agenda-date N donne le dimanche de la semaine courante + N semaines.
Attendu   : une date AAAA-MM-JJ, un dimanche, entre 7N-1 et 7N+8 jours d'aujourd'hui (N = 0, 1, 4).
Pourquoi  : les vues d'agenda bornent leurs horizons par ces dimanches."
  (dolist (n '(0 1 4))
    (let* ((s (my/agenda-date n))
           (time (org-time-string-to-time s))
           (ecart (/ (float-time (time-subtract time (current-time))) 86400)))
      (should (string-match-p "\\`[0-9]\\{4\\}-[0-9]\\{2\\}-[0-9]\\{2\\}\\'" s))
      (should (= 0 (decoded-time-weekday (decode-time time))))
      (should (< (+ (* 7 n) -1) ecart (+ (* 7 n) 8))))))

(ert-deftest my-agenda/commandes-definies ()
  "Objectif : les 6 vues personnalisées existent.
Attendu   : ep, ea, et, ec, ew et ed sont dans org-agenda-custom-commands.
Pourquoi  : ce sont les vues des revues et de l'action quotidienne."
  (dolist (k '("ep" "ea" "et" "ec" "ew" "ed"))
    (should (assoc k org-agenda-custom-commands))))

(ert-deftest my-agenda/eisenhower-filtres-par-contexte ()
  "Objectif : blocs de la matrice d'Eisenhower.
Attendu   : 9 blocs ; le premier filtre commence par +@P-@Detente (P), +@T-@Detente (T), -@Detente (A).
Pourquoi  : le contexte sépare perso et travail ; la détente n'est jamais dans l'Eisenhower."
  (should (= 9 (length (my/agenda-eisenhower-blocks 'A))))
  (should (string-prefix-p "+@P-@Detente" (cadr (car (my/agenda-eisenhower-blocks 'P)))))
  (should (string-prefix-p "+@T-@Detente" (cadr (car (my/agenda-eisenhower-blocks 'T)))))
  (should (string-prefix-p "-@Detente" (cadr (car (my/agenda-eisenhower-blocks 'A))))))

(ert-deftest my-agenda/detente-quatre-blocs ()
  "Objectif : blocs de la vue détente pour une priorité.
Attendu   : 4 blocs ; le premier vaut +@Detente+@10min+PRIORITY=\"A\".
Pourquoi  : la détente est classée par durée (10, 20, 30 min, sans durée)."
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
  "Objectif : priorité retenue pour un titre.
Attendu   : A pour le projet A et ses actions, C pour l'action du projet C, rien pour une NEXT hors projet.
Pourquoi  : une action est classée selon la priorité du PROJET le plus proche."
  (with-org-buffer test-agenda-projets
    (test-goto-heading "Projet A") (should (equal (my/agenda--prio-projet) "A"))
    (test-goto-heading "Action future") (should (equal (my/agenda--prio-projet) "A"))
    (test-goto-heading "Plus tard") (should (equal (my/agenda--prio-projet) "C"))
    (test-goto-heading "Orpheline") (should-not (my/agenda--prio-projet))))

(ert-deftest my-agenda/etat-action ()
  "Objectif : état de date d'une action.
Attendu   : planifiée hier : due ; dans 10 jours : futur ; sans date : sans-date.
Pourquoi  : « due » = date au plus tard aujourd'hui."
  (with-org-buffer test-agenda-projets
    (test-goto-heading "Action due") (should (eq (my/agenda--etat-action) 'due))
    (test-goto-heading "Action future") (should (eq (my/agenda--etat-action) 'futur))
    (test-goto-heading "Action sans date") (should (eq (my/agenda--etat-action) 'sans-date))))

(ert-deftest my-agenda/bilan-projet ()
  "Objectif : BilanProjet.
Attendu   : Projet A : actif ; Projet futur : futur ; Projet vide : aucune.
Pourquoi  : actif si une action n'est pas future, futur si toutes le sont, aucune s'il n'y a pas d'action."
  (with-org-buffer test-agenda-projets
    (test-goto-heading "Projet A") (should (eq (my/agenda--bilan-projet) 'actif))
    (test-goto-heading "Projet futur") (should (eq (my/agenda--bilan-projet) 'futur))
    (test-goto-heading "Projet vide") (should (eq (my/agenda--bilan-projet) 'aucune))))

(ert-deftest my-agenda/skip-projets ()
  "Objectif : filtre des actions par priorité de projet.
Attendu   : une action du projet A est gardée pour (A B) et sautée pour (C) ; l'action du projet C est gardée pour (C).
Pourquoi  : chaque bloc d'agenda ne montre que les projets de ses priorités."
  (with-org-buffer test-agenda-projets
    (test-goto-heading "Action due")
    (should-not (my/agenda-skip-projets '("A" "B")))
    (should (integerp (my/agenda-skip-projets '("C"))))
    (test-goto-heading "Plus tard")
    (should-not (my/agenda-skip-projets '("C")))))

(ert-deftest my-agenda/skip-actions-futures ()
  "Objectif : masquage des actions et projets futurs.
Attendu   : action due gardée ; action future masquée ; action sans date gardée ou masquée selon my/agenda-actions-sans-date ; projet futur masqué ; projet actif gardé.
Pourquoi  : la vue du jour ne montre que ce qui est à faire maintenant."
  (with-org-buffer test-agenda-projets
    (test-goto-heading "Action due") (should-not (my/agenda-skip-actions-futures))
    (test-goto-heading "Action future") (should (integerp (my/agenda-skip-actions-futures)))
    (test-goto-heading "Action sans date")
    (let ((my/agenda-actions-sans-date t)) (should-not (my/agenda-skip-actions-futures)))
    (let ((my/agenda-actions-sans-date nil)) (should (my/agenda-skip-actions-futures)))
    (test-goto-heading "Projet futur") (should (my/agenda-skip-actions-futures))
    (test-goto-heading "Projet A") (should-not (my/agenda-skip-actions-futures))))

(ert-deftest my-agenda/suppression-blocs-vides ()
  "Objectif : suppression des blocs d'agenda vides.
Attendu   : seul « Bloc plein » et son élément restent ; le buffer reste en lecture seule.
Pourquoi  : un bloc vide n'apporte rien à la lecture."
  (let* ((org-agenda-compact-blocks nil)
         (sep (make-string 20 org-agenda-block-separator)))
    (with-temp-buffer
      (insert "Bloc vide\n" sep "\nBloc plein\n  item\n" sep "\nDernier vide\n")
      (org-agenda-delete-empty-blocks)
      (should (equal (buffer-string) (concat "Bloc plein\n  item\n")))
      (should buffer-read-only))))

(ert-deftest my-agenda/hooks-finalisation ()
  "Objectif : traitements appliqués à la fin de chaque agenda.
Attendu   : suppression des blocs vides et coloration des projets sont dans org-agenda-finalize-hook.
Pourquoi  : sans ces hooks, l'agenda garde ses blocs vides et ses projets non colorés."
  (should (memq 'org-agenda-delete-empty-blocks org-agenda-finalize-hook))
  (should (memq 'my/agenda-colorer-projets org-agenda-finalize-hook)))

(defconst test-agenda-deadlines
  (concat "#+TODO: AREA PROJET NEXT | DONE\n"
          "* PROJET [#A] Lointain\nDEADLINE: " (test-date 12) "\n"
          "** NEXT Action datée\nDEADLINE: " (test-date 0) "\n"
          "** PROJET [#B] Sous-projet\n"
          "*** NEXT Action fille\n"
          "* PROJET [#B] Du jour\nDEADLINE: " (test-date 0) "\n"
          "* PROJET [#B] En retard\nDEADLINE: " (test-date -3) "\n"
          "* PROJET [#C] Projet C\nDEADLINE: " (test-date 5) "\n"))

(ert-deftest my-agenda/prefixe-jours-deadline ()
  "Objectif : JoursAvantDeadline d'un titre (INV-PIL-8).
Attendu   : [12] dans 12 jours, [0] aujourd'hui, [-3] dépassée, [-] sans DEADLINE propre ; rien pour une action.
Pourquoi  : l'échéance d'un projet se lit sans ouvrir le projet."
  (with-org-buffer test-agenda-deadlines
    (dolist (c '(("Lointain" . "[12] ") ("Du jour" . "[0] ") ("En retard" . "[-3] ")
                 ("Sous-projet" . "[-] ") ("Action datée" . "")))
      (ert-info ((car c))
        (test-goto-heading (car c))
        (should (equal (my/agenda--prefixe-jours-deadline) (cdr c)))))))

(ert-deftest my-agenda/jours-deadline-seulement-projets-a-et-b ()
  "Objectif : affichage de JoursAvantDeadline dans les vues ea, ep et et (INV-PIL-8).
Attendu   : exactement 4 lignes commencent par [N], toutes des PROJET du bloc « Projets A et B ».
Pourquoi  : les lignes d'action et les autres blocs ne doivent pas changer."
  (dolist (vue '(("ea" . "") ("ep" . "@P") ("et" . "@T")))
    (let* ((dir (make-temp-file "agenda-deadline-" t))
           (src (test-write-file
                 dir "src.org"
                 (concat (if (equal (cdr vue) "") ""
                           (format "#+FILETAGS: :%s:\n" (cdr vue)))
                         test-agenda-deadlines)))
           (org-agenda-files (list src))
           (org-agenda-window-setup 'current-window)
           (org-agenda-sticky nil))
      (unwind-protect
          (ert-info ((car vue))
            (save-window-excursion
              (org-agenda nil (car vue))
              (let* ((texte (buffer-substring-no-properties (point-min) (point-max)))
                     (bloc (car (split-string texte "=\\{10,\\}")))
                     (prefixees (lambda (s)
                                  (cl-remove-if-not
                                   (lambda (l) (string-match-p "\\`\\[-?[0-9]*\\] " l))
                                   (split-string s "\n")))))
                (should (string-prefix-p "Projets A et B" bloc))
                (should (= 4 (length (funcall prefixees texte))))
                (should (equal (funcall prefixees texte) (funcall prefixees bloc)))
                (dolist (re '("^\\[12\\] PROJET \\[#A\\] Lointain"
                              "^\\[-\\] Lointain->PROJET \\[#B\\] Sous-projet"
                              "^\\[0\\] PROJET \\[#B\\] Du jour"
                              "^\\[-3\\] PROJET \\[#B\\] En retard"
                              "^Lointain->NEXT Action datée"))
                  (should (string-match-p re bloc)))
                (should (string-match-p "^PROJET \\[#C\\] Projet C" texte)))))
        (when (get-file-buffer src) (kill-buffer (get-file-buffer src)))
        (delete-directory dir t)))))

(ert-deftest my-agenda/ec-actions-du-jour ()
  "Objectif : vue ec = ActionDuJour (INV-PIL-9).
Attendu   : actions [#A] sans date, du jour ou en retard, de tout projet ou hors projet, détente comprise ;
            ni date future, ni autre priorité, ni TODO, ni DONE, ni ligne PROJET.
Pourquoi  : savoir quoi faire aujourd'hui, sans rien d'autre à l'écran."
  (let* ((dir (make-temp-file "agenda-ec-" t))
         (src (test-write-file
               dir "src.org"
               (concat "#+TODO: PROJET NEXT TODO WAITING DELEGATED TODELEGATE HABIT | DONE\n"
                       "* PROJET [#C] Projet C\n"
                       "** NEXT [#A] Oui sans date\n"
                       "** NEXT [#A] Oui en retard\nSCHEDULED: " (test-date -2) "\n"
                       "** WAITING [#A] Oui échéance du jour\nDEADLINE: " (test-date 0) "\n"
                       "** HABIT [#A] Oui habitude\nSCHEDULED: " (test-date 0) "\n"
                       "** NEXT [#A] Non future\nSCHEDULED: " (test-date 3) "\n"
                       "** TODO [#A] Non à clarifier\n"
                       "** DONE [#A] Non terminée\n"
                       "* PROJET [#A] Non projet A\n"
                       "** NEXT Non sans priorité\n"
                       "** NEXT [#B] Non priorité B\nSCHEDULED: " (test-date 0) "\n"
                       "* NEXT [#A] Oui hors projet\n"
                       "* NEXT [#A] Oui détente :@Detente:\n")))
         (org-agenda-files (list src))
         (org-agenda-window-setup 'current-window)
         (org-agenda-sticky nil))
    (unwind-protect
        (save-window-excursion
          (org-agenda nil "ec")
          (let ((lignes (split-string (buffer-substring-no-properties (point-min) (point-max))
                                      "\n" t)))
            (should (equal "Actions du jour (#A)" (car lignes)))
            (should (equal '("NEXT Oui sans date (Projet C)"
                             "NEXT Oui en retard (Projet C)"
                             "NEXT Oui hors projet"
                             "NEXT Oui détente :@Detente:"
                             "HABIT Oui habitude (Projet C)"
                             "WAITING Oui échéance du jour (Projet C)")
                           (cdr lignes)))))
      (when (get-file-buffer src) (kill-buffer (get-file-buffer src)))
      (delete-directory dir t))))

(ert-deftest my-agenda/ec-affichage ()
  "Objectif : affichage de la vue ec (INV-PIL-10).
Attendu   : TYPE titre :tags: (parent < grand-parent) ; ni [#A], ni arbre de dates ; tri par type ;
            fichier Org inchangé.
Pourquoi  : lire d'abord l'action, puis d'où elle vient."
  (let* ((dir (make-temp-file "agenda-ec-" t))
         (contenu (concat "#+TODO: AREA PROJET NEXT WAITING DELEGATED TODELEGATE HABIT | DONE\n"
                          "* AREA Prévention\n"
                          "** DELEGATED [#A] Réserver la salle :@Lea:\n"
                          "** PROJET [#B] Fiche d'entreprise\n"
                          "*** WAITING [#A] Recevoir le plan :@Bob:\n"
                          "*** HABIT [#A] Relire\n"
                          "*** TODELEGATE [#A] Imprimer\n"
                          "*** NEXT [#A] Appeler\n"
                          "* Journal\n** 2026\n*** 2026-W52\n**** 2026-12-22 Tuesday\n"
                          "***** Revue\n****** NEXT [#A] Marcher\n"
                          "* 2026\n** 2026-12 December\n*** 2026-12-22 Tuesday\n**** NEXT [#A] Noter\n"))
         (src (test-write-file dir "src.org" contenu))
         (org-agenda-files (list src))
         (org-agenda-window-setup 'current-window)
         (org-agenda-sticky nil))
    (unwind-protect
        (save-window-excursion
          (org-agenda nil "ec")
          (should (equal '("NEXT Appeler (Fiche d'entreprise < Prévention)"
                           "NEXT Marcher (Revue)"
                           "NEXT Noter"
                           "TODELEGATE Imprimer (Fiche d'entreprise < Prévention)"
                           "HABIT Relire (Fiche d'entreprise < Prévention)"
                           "WAITING Recevoir le plan :@Bob: (Fiche d'entreprise < Prévention)"
                           "DELEGATED Réserver la salle :@Lea: (Prévention)")
                         (cdr (split-string (buffer-substring-no-properties (point-min) (point-max))
                                            "\n" t))))
          (should (equal contenu (with-current-buffer (get-file-buffer src) (buffer-string)))))
      (when (get-file-buffer src) (kill-buffer (get-file-buffer src)))
      (delete-directory dir t))))

(ert-deftest my-agenda/ec-ordre-couvre-tous-les-types ()
  "Objectif : ordre des types d'action de la vue ec.
Attendu   : exactement les HeadingSuivi du noyau partagé.
Pourquoi  : un type oublié serait rangé à la fin sans prévenir."
  (should (equal (sort (copy-sequence my/agenda-actions-du-jour-ordre) #'string<)
                 (sort (copy-sequence my/agenda--etats-actions) #'string<))))

(ert-deftest my-agenda/sans-arbre-de-dates ()
  "Objectif : retrait de l'arbre de dates du Journal.
Attendu   : seulement en tête du chemin ; un projet nommé « Journal » ou « 2026-12 Budget » est gardé.
Pourquoi  : ne jamais cacher un vrai projet."
  (dolist (c '((("Journal" "2026" "2026-W52" "2026-12-22 Tuesday" "Revue") . ("Revue"))
               (("2026" "2026-12 December" "2026-12-22 Tuesday") . nil)
               (("Journal" "Idées") . ("Journal" "Idées"))
               (("Travail" "2026" "2026-12 Budget") . ("Travail" "2026" "2026-12 Budget"))
               (nil . nil)))
    (should (equal (cdr c) (my/agenda--sans-arbre-de-dates (car c))))))
