;;; test-pilotage-exemples.el --- Pilotage : spécification par l'exemple -*- lexical-binding: t; -*-
;;
;; Les cas sont dans test/pilotage/exemples/, lisibles sans Lisp :
;;   projets.org                 MesProjets d'exemple ; chaque titre porte ce que le
;;                               pilotage doit calculer (propriétés *_ATTENDU + POURQUOI)
;;   revu-entree / revu-attendu  avant / après le marquage REVU de la revue par acteur
;;   vues.org                    vues d'agenda, filtres Eisenhower, vue par acteur, raccourcis
(require 'test-helper)

(defconst test-pilotage-exemples (test-exemple-dir "pilotage"))

(defun test-pilotage-fichier (nom) (expand-file-name nom test-pilotage-exemples))

(defmacro test-pilotage-verifier (propriete calcul)
  "Pour chaque titre portant PROPRIETE, CALCUL (évalué au titre) doit donner la valeur."
  `(with-temp-buffer
     (insert (test-exemple-lire (test-pilotage-fichier "projets.org")))
     (org-mode)
     (let ((vus 0))
       (org-map-entries
        (lambda ()
          (let ((attendu (org-entry-get nil ,propriete)))
            (when attendu
              (setq vus (1+ vus))
              (let ((obtenu ,calcul))
                (ert-info ((format "%s : attendu %s, obtenu %s (%s)"
                                   (org-get-heading t t t t) attendu obtenu
                                   (org-entry-get nil "POURQUOI")))
                  (should (equal attendu obtenu))))))))
       (should (> vus 0)))))

(ert-deftest pilotage-exemples/bilan-projet ()
  "Objectif : BilanProjet de chaque PROJET de projets.org.
Attendu   : la propriété BILAN_ATTENDU (actif, futur ou aucune).
Pourquoi  : le bilan colore et filtre les projets dans l'agenda (voir POURQUOI de chaque projet)."
  (test-pilotage-verifier "BILAN_ATTENDU" (symbol-name (my/agenda--bilan-projet))))

(ert-deftest pilotage-exemples/etat-des-actions ()
  "Objectif : état de date de chaque action de projets.org.
Attendu   : la propriété ETAT_ATTENDU (due, futur ou sans-date).
Pourquoi  : « due » = SCHEDULED ou DEADLINE au plus tard aujourd'hui ; c'est ce qui décide de l'affichage."
  (test-pilotage-verifier "ETAT_ATTENDU" (symbol-name (my/agenda--etat-action))))

(ert-deftest pilotage-exemples/priorite-heritee ()
  "Objectif : priorité retenue pour chaque action de projets.org.
Attendu   : la propriété PRIORITE_ATTENDUE (celle du PROJET le plus proche, ou « aucune »).
Pourquoi  : une action est classée dans l'agenda selon la priorité de son projet."
  (test-pilotage-verifier "PRIORITE_ATTENDUE" (or (my/agenda--prio-projet) "aucune")))

(ert-deftest pilotage-exemples/elements-masques ()
  "Objectif : projets et actions masqués dans les blocs projets de l'agenda.
Attendu   : la propriété MASQUEE_ATTENDU (oui ou non).
Pourquoi  : un projet ou une action entièrement futurs n'encombrent pas la vue du jour."
  (test-pilotage-verifier "MASQUEE_ATTENDU"
                          (let ((my/agenda-actions-sans-date t))
                            (if (my/agenda-skip-actions-futures) "oui" "non"))))

(ert-deftest pilotage-exemples/marquage-revu ()
  "Objectif : marquage REVU des éléments du Journal (revue par acteur).
Attendu   : revu-entree.org devient revu-attendu.org quand on marque chaque titre.
Pourquoi  : seuls les titres avec mot-clé sous « Journal » deviennent « REVU [date du jour] »."
  (let ((entree (test-exemple-sans-commentaires
                 (test-exemple-lire (test-pilotage-fichier "revu-entree.org"))))
        (attendu (test-exemple-lire (test-pilotage-fichier "revu-attendu.org"))))
    (with-org-buffer entree
      ;; comme M-A : seuls les titres sous « Journal » sont marqués
      (org-map-entries (lambda () (when (fpe-org-under-journal-p) (fpe-org-mark-as-reviewed))))
      (should (equal attendu (buffer-substring-no-properties (point-min) (point-max)))))))

(ert-deftest pilotage-exemples/vues-definies ()
  "Objectif : les vues d'agenda du tableau « vues » existent.
Attendu   : chaque touche du tableau est une commande d'agenda personnalisée.
Pourquoi  : ce sont les vues utilisées en DailyReview, WeeklyReview et pour agir."
  (dolist (l (test-exemple-table (test-pilotage-fichier "vues.org") "vues"))
    (ert-info ((car l)) (should (assoc (car l) org-agenda-custom-commands)))))

(ert-deftest pilotage-exemples/filtres-eisenhower ()
  "Objectif : filtre du premier bloc Eisenhower selon le contexte.
Attendu   : tableau « eisenhower » de vues.org.
Pourquoi  : @P et @T séparent le perso du travail ; la détente est toujours exclue."
  (dolist (l (test-exemple-table (test-pilotage-fichier "vues.org") "eisenhower"))
    (ert-info ((format "%S" l))
      (should (string-prefix-p (nth 1 l)
                               (cadr (car (my/agenda-eisenhower-blocks (intern (car l))))))))))

(ert-deftest pilotage-exemples/vue-par-acteur ()
  "Objectif : filtres de la vue par acteur pour @Bob.
Attendu   : 12 blocs ; ceux du tableau « acteur » ont exactement ce filtre.
Pourquoi  : @Bob = responsable (TagActeur), Bob = contributeur (TagContributeur)."
  (let ((blocs (let ((org-agenda-custom-commands nil))
                 (cl-letf (((symbol-function 'org-agenda) #'ignore))
                   (generate-org-agenda-command "@Bob"))
                 (nth 2 (assoc "TMP" org-agenda-custom-commands)))))
    (should (= 12 (length blocs)))
    (dolist (l (test-exemple-table (test-pilotage-fichier "vues.org") "acteur"))
      (ert-info ((format "%S" l))
        (should (equal (nth 1 l) (cadr (nth (1- (string-to-number (car l))) blocs))))))))

(ert-deftest pilotage-exemples/raccourcis ()
  "Objectif : raccourcis du pilotage.
Attendu   : tableau « raccourcis » de vues.org.
Pourquoi  : M-a et M-A lancent la revue par acteur."
  (dolist (l (test-exemple-table (test-pilotage-fichier "vues.org") "raccourcis"))
    (ert-info ((car l))
      (should (eq (global-key-binding (kbd (car l))) (intern (nth 1 l)))))))
