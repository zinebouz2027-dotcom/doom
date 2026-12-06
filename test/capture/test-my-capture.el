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
Attendu   : T, TX…TD, S, Sk…Ss, t, n, j, p, f, D et w existent.
Pourquoi  : ce sont les captures utilisées au quotidien."
  (dolist (k '("T" "TX" "TN" "TH" "TC" "TV" "TD" "S" "Sk" "Sd" "Sm" "Ss"
               "t" "n" "j" "p" "f" "D" "w"))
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
