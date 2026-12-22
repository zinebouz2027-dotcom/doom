;;; test-my-capture.el -*- lexical-binding: t; -*-
(require 'test-helper)

(defun test-capture-modeles ()
  "Modèles complets (hors entrées de groupe)."
  (cl-remove-if (lambda (m) (= 2 (length m))) org-capture-templates))

(ert-deftest my-capture/touches-uniques ()
  "Objectif : unicité des touches de capture.
Attendu   : aucune touche n'apparaît deux fois.
Pourquoi  : deux modèles sur la même touche : seul le premier serait accessible."
  (let ((keys (mapcar #'car org-capture-templates)))
    (should (equal keys (delete-dups (copy-sequence keys))))))

(ert-deftest my-capture/touches-attendues ()
  "Objectif : présence de toutes les touches.
Attendu   : T, TX…TD, S, Sk…Ss, t, n, j, p, f, D, w, P et Pt, Pn, Pj, Pp, PD, Pw existent.
Pourquoi  : ce sont les captures utilisées au quotidien."
  (dolist (k '("T" "TX" "TN" "TH" "TC" "TV" "TD" "S" "Sk" "Sd" "Sm" "Ss"
               "t" "n" "j" "p" "f" "D" "w" "P" "Pt" "Pn" "Pj" "Pp" "PD" "Pw"))
    (should (assoc k org-capture-templates))))

(ert-deftest my-capture/groupes-avant-sous-touches ()
  "Objectif : ordre du menu de capture.
Attendu   : chaque touche à 2 lettres suit l'entrée de groupe de sa première lettre.
Pourquoi  : Org exige le groupe (T, S) avant ses sous-touches."
  ;; Une touche à 2 caractères doit suivre l'entrée de groupe de son préfixe.
  (let (vus)
    (dolist (m org-capture-templates)
      (when (= 2 (length (car m)))
        (should (member (substring (car m) 0 1) vus)))
      (push (car m) vus))))

(ert-deftest my-capture/structure-des-modeles ()
  "Objectif : forme de chaque modèle.
Attendu   : type entry, destination file+headline / file+datetree / file+olp+datetree, gabarit texte, options en paires.
Pourquoi  : un modèle mal formé ferait échouer la capture."
  (dolist (m (test-capture-modeles))
    (should (eq (nth 2 m) 'entry))
    (should (memq (car (nth 3 m)) '(file+headline file+datetree file+olp+datetree)))
    (should (stringp (nth 4 m)))
    ;; Les options forment une plist valide.
    (should (cl-evenp (length (nthcdr 5 m))))))

(ert-deftest my-capture/pointage ()
  "Objectif : pointage du temps.
Attendu   : TX, Sk, Ss, j, p, D, w pointent (:clock-in, :clock-keep) ; t, n, f ne pointent pas.
Pourquoi  : on pointe le temps d'un point ou d'une revue, pas une simple collecte ni une réunion future."
  (dolist (k '("TX" "Sk" "Ss" "j" "p" "D" "w"))
    (let ((m (assoc k org-capture-templates)))
      (should (plist-get (nthcdr 5 m) :clock-in))
      (should (plist-get (nthcdr 5 m) :clock-keep))))
  (dolist (k '("t" "n" "f"))
    (should-not (plist-get (nthcdr 5 (assoc k org-capture-templates)) :clock-in))))

(ert-deftest my-capture/destinations ()
  "Objectif : destinations des captures.
Attendu   : t → Inbox de org-default-travail-file ; TX → org-default-point-file ; f → arbre par semaine.
Pourquoi  : collecte dans l'Inbox, points dans le Journal hebdomadaire."
  (should (eq (nth 1 (nth 3 (assoc "t" org-capture-templates))) 'org-default-travail-file))
  (should (equal (nth 2 (nth 3 (assoc "t" org-capture-templates))) "Inbox"))
  (should (eq (nth 1 (nth 3 (assoc "TX" org-capture-templates))) 'org-default-point-file))
  (should (eq 'week (plist-get (nthcdr 5 (assoc "f" org-capture-templates)) :tree-type))))

(ert-deftest my-capture/tiroir-id-dans-les-modeles-personnes ()
  "Objectif : identifiant unique des points individuels.
Attendu   : les modèles TX…TD contiennent %(org-id-uuid).
Pourquoi  : chaque compte rendu peut être lié (lien id:)."
  (dolist (k '("TX" "TN" "TH" "TC" "TV" "TD"))
    (should (string-match-p "%(org-id-uuid)" (nth 4 (assoc k org-capture-templates))))))

(ert-deftest my-capture/coller-personnes ()
  "Objectif : M-p avec une liste Outlook.
Attendu   : « DUPONT, Jean; MARTIN, Paul (EXT); BERNARD , Léa ; » → 3 liens roam, un par ligne, sans (EXT).
Pourquoi  : saisir les participants sans retaper les noms."
  (cl-letf (((symbol-function 'gui-get-selection) (lambda (&rest _) nil)))
    (with-temp-buffer
      (let ((kill-ring (list "DUPONT, Jean; MARTIN, Paul (EXT);\n BERNARD , Léa ;")))
        (fpe-paste-personnes)
        (should (equal (buffer-string)
                       "[[roam:JeanDUPONT]]\n[[roam:PaulMARTIN]]\n[[roam:LéaBERNARD]]"))))))

(ert-deftest my-capture/coller-personnes-sans-virgule ()
  "Objectif : M-p avec un texte sans virgule.
Attendu   : le texte est collé tel quel.
Pourquoi  : ce n'est pas une liste de personnes."
  (cl-letf (((symbol-function 'gui-get-selection) (lambda (&rest _) "Texte libre")))
    (with-temp-buffer
      (fpe-paste-personnes)
      (should (equal (buffer-string) "Texte libre")))))

(ert-deftest my-capture/raccourci ()
  "Objectif : raccourci M-p.
Attendu   : M-p → fpe-paste-personnes.
Pourquoi  : accès direct."
  (should (eq (global-key-binding (kbd "M-p")) 'fpe-paste-personnes)))

;;;; Titres de destination créés s'ils manquent (« Heading not found on level 1: Journal »)

(defmacro with-journal (contenu &rest body)
  (declare (indent 1))
  `(let* ((dir (file-name-as-directory (make-temp-file "journal-" t)))
          (org-directory dir)
          (org-default-point-file (expand-file-name "journal.txt" dir)))
     (when ,contenu (with-temp-file org-default-point-file (insert ,contenu)))
     (unwind-protect (progn ,@body)
       (let ((b (find-buffer-visiting org-default-point-file)))
         (when b (with-current-buffer b (set-buffer-modified-p nil)) (kill-buffer b))))))

(defun test-journal-contenu ()
  (with-temp-buffer (insert-file-contents org-default-point-file) (buffer-string)))

(ert-deftest my-capture/olp-cible ()
  "Objectif : lecture du chemin de titres d'une destination.
Attendu   : file+olp+datetree et file+datetree avec « Journal » → (fichier \"Journal\") ; sans chemin ou file+headline → rien.
Pourquoi  : seules les destinations avec un chemin de titres ont besoin d'être préparées."
  (let ((org-directory "/tmp/") (org-default-point-file "/tmp/j.txt"))
    (should (equal (my/capture--olp-cible '(file+olp+datetree org-default-point-file "Journal"))
                   '("/tmp/j.txt" "Journal")))
    (should (equal (my/capture--olp-cible '(file+datetree org-default-point-file "Journal"))
                   '("/tmp/j.txt" "Journal")))
    (should-not (my/capture--olp-cible '(file+datetree org-default-point-file)))
    (should-not (my/capture--olp-cible '(file+headline "x.txt" "Inbox")))))

(ert-deftest my-capture/journal-cree-s-il-manque ()
  "Objectif : « * Journal » absent.
Attendu   : il est ajouté à la fin ; l'en-tête, « * Autre » et le « ** Journal » de niveau 2 sont conservés.
Pourquoi  : Org refuse la capture si « * Journal » de niveau 1 manque."
  (with-journal "#+TODO: TODO | DONE\n* Autre\n** Journal\n"
    (my/capture--avant-cible '(file+olp+datetree org-default-point-file "Journal"))
    (let ((c (test-journal-contenu)))
      (should (string-match-p "^\\* Journal$" c))
      (should (string-match-p "\\`#\\+TODO: TODO | DONE\n\\* Autre\n\\*\\* Journal\n" c)))))

(ert-deftest my-capture/journal-existant-intact ()
  "Objectif : « * Journal :tag: » déjà présent.
Attendu   : fichier inchangé.
Pourquoi  : le titre existe ; ses tags n'empêchent pas de le reconnaître."
  (with-journal "* Journal :tag:\n** 2026\n* Fin\n"
    (my/capture--avant-cible '(file+olp+datetree org-default-point-file "Journal"))
    (should (equal "* Journal :tag:\n** 2026\n* Fin\n" (test-journal-contenu)))))

(ert-deftest my-capture/journal-fichier-absent ()
  "Objectif : fichier journal inexistant.
Attendu   : il est créé avec « * Journal ».
Pourquoi  : premier usage sur un nouveau poste."
  (with-journal nil
    (my/capture--avant-cible '(file+olp+datetree org-default-point-file "Journal"))
    (should (equal "* Journal\n" (test-journal-contenu)))))

(ert-deftest my-capture/olp-sur-plusieurs-niveaux ()
  "Objectif : chemin de deux titres B > C.
Attendu   : « ** C » est créé sous « * B ».
Pourquoi  : chaque titre manquant est créé à son niveau, sous son parent."
  (with-journal "* A\n* B\n"
    (my/capture-assurer-olp org-default-point-file '("B" "C"))
    (should (equal "* A\n* B\n** C\n" (test-journal-contenu)))))

(ert-deftest my-capture/capture-reelle-dans-un-journal-vide ()
  "Objectif : vraie capture « Sd » dans un journal vide.
Attendu   : « * Journal », l'année et « Detente » sont présents.
Pourquoi  : de bout en bout : plus d'erreur « Heading not found on level 1: Journal »."
  (with-journal ""
    (require 'org-capture) (require 'org-clock)
    (let ((org-clock-persist nil))
      (org-capture nil "Sd")
      (when (org-clocking-p) (org-clock-out nil t))
      (org-capture-finalize)
      (when (org-clocking-p) (org-clock-out nil t))
      (let ((c (test-journal-contenu)))
        (should (string-match-p "^\\* Journal$" c))
        (should (string-match-p "^\\*\\* [0-9]\\{4\\}$" c))
        (should (string-match-p "Detente" c))))))

;;;; Captures perso (Pt, Pn, Pj, Pp, PD, Pw)

(defmacro with-fichiers-perso (&rest corps)
  "CORPS avec AClasser.txt et journal.txt existants et les fichiers perso absents."
  (declare (indent 0))
  `(let* ((dir (file-name-as-directory (make-temp-file "perso-" t)))
          (org-directory dir) (org-agenda-files nil) (org-clock-persist nil)
          (org-default-travail-file (concat dir "Tmp/AClasser.txt"))
          (org-default-point-file (concat dir "Tmp/journal.txt"))
          (org-default-perso-travail-file (concat dir "Tmp/PersoAClasser.txt"))
          (org-default-perso-point-file (concat dir "Tmp/PersoJournal.txt")))
     (require 'org-capture) (require 'org-clock)
     (make-directory (concat dir "Tmp/"))
     (with-temp-file org-default-travail-file (insert "#+TODO: NEXT TODO | DONE\n* Inbox\n"))
     (with-temp-file org-default-point-file (insert "#+TODO: TOREVIEW | REVU\n* Journal\n"))
     (unwind-protect (progn ,@corps)
       (dolist (f (directory-files (concat dir "Tmp/") t "txt\\'"))
         (when-let* ((b (find-buffer-visiting f)))
           (with-current-buffer b (set-buffer-modified-p nil))
           (kill-buffer b))))))

(defun test-perso-capturer (touche)
  (org-capture nil touche)
  (when (org-clocking-p) (org-clock-out nil t))
  (org-capture-finalize)
  (when (org-clocking-p) (org-clock-out nil t)))

(defun test-perso-lire (f) (with-temp-buffer (insert-file-contents f) (buffer-string)))

(ert-deftest my-capture/perso-memes-gabarits ()
  "Objectif : Pt, Pn, Pj, Pp, PD, Pw sont les mêmes captures que t, n, j, p, D, w.
Attendu   : même gabarit et mêmes options ; seul le fichier change.
Pourquoi  : une évolution de t, n, j, p, D ou w doit aussi s'appliquer côté perso."
  (dolist (k '("t" "n" "j" "p" "D" "w"))
    (let ((pro (assoc k org-capture-templates))
          (perso (assoc (concat "P" k) org-capture-templates)))
      (should (equal (nthcdr 4 pro) (nthcdr 4 perso)))
      (should (equal (nthcdr 2 (nth 3 pro)) (nthcdr 2 (nth 3 perso)))))))

(ert-deftest my-capture/perso-captures-reelles ()
  "Objectif : vraies captures Pn, Pt, Pj, Pp, PD, Pw alors que les fichiers perso n'existent pas.
Attendu   : fichiers créés avec @P et la ligne #+TODO: ; mots-clés reconnus ; fichiers pro intacts.
Pourquoi  : première utilisation, sans mélanger perso et travail."
  (with-fichiers-perso
    (let ((pro (mapcar #'test-perso-lire (list org-default-travail-file org-default-point-file))))
      (mapc #'test-perso-capturer '("Pn" "Pt" "Pj" "Pp" "PD" "Pw"))
      (let ((inbox (test-perso-lire org-default-perso-travail-file))
            (journal (test-perso-lire org-default-perso-point-file)))
        (should (string-prefix-p (concat "#+FILETAGS: :@P:\n" test-mcp-todo) inbox))
        (should (string-match-p "^\\* Inbox\n\\*\\* NEXT" inbox))
        (should (string-match-p "^\\*\\* TODO" inbox))
        (should (string-prefix-p (concat "#+FILETAGS: :@P:\n" test-mcp-todo) journal))
        (should (string-match-p "^\\* Journal$" journal))
        (should (string-match-p "^\\*+ TOREVIEW \\[" journal))
        (should (string-match-p "^\\*+ \\[.*\\[DailyReview\\]\\]" journal))
        (should (string-match-p "^\\*+ \\[.*\\[WeeklyReview\\]\\]" journal)))
      (with-current-buffer (find-file-noselect org-default-perso-travail-file)
        (goto-char (point-min)) (re-search-forward "^\\*\\* NEXT")
        (should (equal "NEXT" (org-get-todo-state)))
        (should (member "@P" (org-get-tags))))
      (should (member org-default-perso-travail-file org-agenda-files))
      (should (member org-default-perso-point-file org-agenda-files))
      (should (equal pro (mapcar #'test-perso-lire
                                 (list org-default-travail-file org-default-point-file)))))))

(ert-deftest my-capture/perso-fichier-existant-conserve ()
  "Objectif : fichier perso déjà présent.
Attendu   : son contenu n'est pas modifié par la préparation.
Pourquoi  : ne jamais écraser un en-tête personnalisé."
  (with-fichiers-perso
    (with-temp-file org-default-perso-travail-file (insert "* Inbox\n** Existant\n"))
    (my/capture-assurer-fichier-perso 'org-default-perso-travail-file)
    (should (equal "* Inbox\n** Existant\n" (test-perso-lire org-default-perso-travail-file)))))

(ert-deftest my-capture/perso-entete-todo-toujours-complet ()
  "Objectif : ligne #+TODO: d'un fichier perso créé (INV-CAP-3).
Attendu   : celle du fichier source si elle est complète, sinon la séquence de référence.
Pourquoi  : sans NEXT déclaré, les actions perso n'apparaissent dans aucune vue d'agenda."
  (let ((complete "#+TODO: AREA PROJET OBJECTIF NEXT(n) TODO(t) WAITING DELEGATED TODELEGATE SOMEDAY HABIT TOREVIEW | DONE(d!) KILL\n"))
    (dolist (cas `((,complete . ,complete)              ; complète, personnalisée : copiée
                   ("#+TODO: TOREVIEW | REVU\n" . ,test-mcp-todo)
                   ("" . ,test-mcp-todo)
                   (nil . ,test-mcp-todo)))             ; fichier source absent
      (with-fichiers-perso
        (if (car cas)
            (with-temp-file org-default-point-file (insert (car cas) "* Journal\n"))
          (delete-file org-default-point-file))
        (my/capture-assurer-fichier-perso 'org-default-perso-point-file)
        (ert-info ((format "%S" (car cas)))
          (should (equal (concat "#+FILETAGS: :@P:\n" (cdr cas))
                         (test-perso-lire org-default-perso-point-file))))))))

(ert-deftest my-capture/perso-daily-dans-la-vue-ec ()
  "Objectif : les NEXT [#A] de PersoJournal.txt dans la vue ec (actions du jour).
Attendu   : après une capture PD, elles y sont si le fichier vient d'être créé ; elles n'y sont
            pas si un fichier existant n'a pas de ligne #+TODO: avec NEXT.
Pourquoi  : Org ne reconnaît une action que si son mot-clé est déclaré dans le fichier."
  (dolist (cas '((nil . t) ("* Journal\n" . nil)))
    (with-fichiers-perso
      (when (car cas)
        (with-temp-file org-default-perso-point-file (insert (car cas)))
        (setq org-agenda-files (list org-default-perso-point-file)))
      (test-perso-capturer "PD")
      (with-current-buffer (find-buffer-visiting org-default-perso-point-file) (save-buffer))
      (let ((org-agenda-window-setup 'current-window) (org-agenda-sticky nil))
        (save-window-excursion
          (org-agenda nil "ec")
          (goto-char (point-min))
          (ert-info ((format "%S" (car cas)))
            (should (eq (cdr cas) (and (re-search-forward "^NEXT Faire Tchigong" nil t) t)))))))))

(ert-deftest my-capture/audit-dans-la-weekly ()
  "Objectif : rappel de l'AuditFormel dans les revues (INV-CAP-4).
Attendu   : une action NEXT « Lancer l’audit » dans w et Pw, sous « Clôture de la weekly » ; rien dans D et PD ;
            la commande citée existe.
Pourquoi  : l'audit est à la demande, sans rappel il serait oublié."
  (let ((ligne "^\\*\\* Clôture de la weekly\n\\*\\*\\* NEXT Lancer l’audit .*(M-x gtd-audit-buffer)"))
    (dolist (k '("w" "Pw"))
      (should (string-match-p ligne (nth 4 (assoc k org-capture-templates)))))
    (dolist (k '("D" "PD"))
      (should-not (string-match-p "gtd-audit" (nth 4 (assoc k org-capture-templates)))))
    (should (commandp 'gtd-audit-buffer))))

(ert-deftest my-capture/actions-area-dans-la-weekly ()
  "Objectif : recherche des projets cachés sous une AREA (INV-CAP-5).
Attendu   : une action NEXT « Regrouper en PROJET » dans w et Pw, sous « Revue complète des projets ».
Pourquoi  : l'audit ne voit pas que plusieurs actions isolées visent le même résultat."
  (dolist (k '("w" "Pw"))
    (should (string-match-p
             "^\\*\\* Revue complète des projets\n\\(?:\\*\\*\\* .*\n\\)*\\*\\*\\* NEXT Regrouper en PROJET"
             (nth 4 (assoc k org-capture-templates))))))
