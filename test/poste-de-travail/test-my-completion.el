;;; test-my-completion.el --- Complétion (minibuffer et fichiers) -*- lexical-binding: t; -*-
(require 'test-helper)

(ert-deftest my-completion/ignore-case ()
  "Objectif : complétion sans tenir compte des majuscules.
Attendu   : completion-ignore-case est actif.
Pourquoi  : « mesprojets » trouve « MesProjets »."
  (should completion-ignore-case))

;;;; Complétion : recherche approximative à la demande (~motif)

(ert-deftest my-editing/tilde-active-la-recherche-approximative ()
  "Objectif : préfixe ~ dans le minibuffer.
Attendu   : « ~mepr » → (orderless-flex . \"mepr\"), quelle que soit la position du mot.
Pourquoi  : recherche approximative à la demande (décision du 2026-12-05)."
  (should (equal (my/orderless-flex-tilde "~mepr" 0 1) '(orderless-flex . "mepr")))
  (should (equal (my/orderless-flex-tilde "~mepr" 1 2) '(orderless-flex . "mepr"))))

(ert-deftest my-editing/sans-tilde-orderless-par-defaut ()
  "Objectif : mots sans ~.
Attendu   : « mepr », « mes », « ~ » seul et « a~b » ne déclenchent rien.
Pourquoi  : la recherche exacte reste le comportement par défaut."
  (should-not (my/orderless-flex-tilde "mepr" 0 1))
  (should-not (my/orderless-flex-tilde "mes" 0 2))
  (should-not (my/orderless-flex-tilde "~" 0 1))     ; ~ seul : caractère ordinaire
  (should-not (my/orderless-flex-tilde "a~b" 0 1)))

(ert-deftest my-editing/dispatcher-ajoute-quand-orderless-se-charge ()
  "Objectif : activation du préfixe ~.
Attendu   : au chargement d'orderless, la fonction est ajoutée une seule fois.
Pourquoi  : Doom charge orderless après la configuration."
  (require 'orderless)                     ; bouchon test/stubs/orderless.el
  (should (memq #'my/orderless-flex-tilde orderless-style-dispatchers))
  ;; et une seule fois, même si la config est rechargée
  (add-to-list 'orderless-style-dispatchers #'my/orderless-flex-tilde)
  (should (= 1 (cl-count #'my/orderless-flex-tilde orderless-style-dispatchers))))

(ert-deftest my-editing/flex-trouve-mesprojets-avec-mepr ()
  "Objectif : recherche approximative d'Emacs.
Attendu   : « mepr » trouve « MesProjets.txt ».
Pourquoi  : c'est ce que fait orderless-flex avec ~mepr."
  (let ((completion-ignore-case t)
        (completion-styles '(flex)))
    (should (member "MesProjets.txt"
                    (completion-all-completions "mepr" '("MesProjets.txt" "Journal.txt") nil 4)))))

;;;; M-. / M-§ : liens Org-roam restreints ou complets

(ert-deftest my-completion/fichiers-restreints ()
  "Objectif : fichiers dont M-. propose les nœuds.
Attendu   : MesProjets.txt et Reference*.txt : oui ; Personnes.txt, .bak, AReference.txt, .org, rien : non.
Pourquoi  : M-. ne propose que les projets et les références."
  (dolist (f '("/x/RoamNotes/MesProjets.txt" "/x/RoamNotes/ReferenceGeneral.txt"
               "/x/RoamNotes/ReferenceStago.txt" "Reference.txt"))
    (should (my/completion--fichier-restreint-p f)))
  (dolist (f '("/x/RoamNotes/Personnes.txt" "/x/MesProjets.txt.bak" "/x/AReference.txt"
               "/x/ReferenceGeneral.org" nil))
    (should-not (my/completion--fichier-restreint-p f))))

;; Un nœud de test = (TITRE FICHIER ID) ; org-roam n'est pas chargé ici.
(defvar org-roam-post-node-insert-hook nil)
(defmacro with-noeuds (noeuds &rest body)
  "Exécute BODY avec NOEUDS, liste de (TITRE FICHIER ID), comme base Org-roam."
  (declare (indent 1))
  `(cl-letf (((symbol-function 'org-roam-node-list) (lambda () ,noeuds))
             ((symbol-function 'org-roam-node-title) (lambda (n) (nth 0 n)))
             ((symbol-function 'org-roam-node-formatted) (lambda (n) (nth 0 n)))
             ((symbol-function 'org-roam-node-file) (lambda (n) (nth 1 n)))
             ((symbol-function 'org-roam-node-id) (lambda (n) (nth 2 n))))
     (let ((my/completion--liste-roam nil)) ,@body)))

(defconst test-noeuds
  '(("Migration SIRH" "/r/MesProjets.txt" "prj1")
    ("Plan de charge" "/r/ReferenceStago.txt" "ref1")
    ("Oiseaux migrateurs" "/r/Personnes.txt" "per1")))

(ert-deftest my-completion/m-point-filtre-les-noeuds ()
  "Objectif : nœuds proposés par M-. et M-§.
Attendu   : M-. propose MesProjets et ReferenceStago, pas Personnes ; M-§ propose les trois.
Pourquoi  : M-. restreint, M-§ propose tout."
  (with-noeuds test-noeuds
    (cl-letf (((symbol-function 'completion-at-point) #'ignore))
      (with-temp-buffer
        (my/roam-inserer-lien-gtd)
        (should (equal (mapcar #'car (cdr my/completion--liste-roam))
                       '("Migration SIRH" "Plan de charge")))
        (my/roam-inserer-lien-tous)
        (should (= 3 (length (cdr my/completion--liste-roam))))))))

(ert-deftest my-completion/lien-insere-au-curseur ()
  "Objectif : M-§ et M-. de bout en bout, avec un seul nœud possible.
Attendu   : le mot tapé est remplacé par le lien vers le nœud (tableau « lien »).
Pourquoi  : le lien doit viser l'ID du nœud, pas seulement écrire son titre."
  (let ((lignes (test-exemple-table
                 (expand-file-name "completion.org" (test-exemple-dir "poste-de-travail"))
                 "lien")))
    (should lignes)
    (with-noeuds test-noeuds
      (dolist (l lignes)
        (ert-info ((format "%S" l))
          (with-temp-buffer
            (insert (nth 0 l))
            (funcall (lookup-key org-mode-map (kbd (nth 1 l))))
            ;; Pas de boucle de commandes en batch : fermer la liste nous-mêmes.
            (completion-in-region-mode -1)
            (should (equal (buffer-string) (nth 2 l)))))))))

(ert-deftest my-completion/titres-en-double ()
  "Objectif : plusieurs nœuds de même titre.
Attendu   : le fichier est ajouté au titre ; dans un même fichier, le début de l'ID aussi.
Pourquoi  : sinon on ne pourrait pas choisir le bon nœud."
  (with-noeuds nil
    (should (equal (mapcar #'car (my/completion--noeuds-table
                                  '(("Point" "/r/A.txt" "id-a") ("Point" "/r/B.txt" "id-b")
                                    ("Point" "/r/B.txt" "id-c") ("Seul" "/r/A.txt" "id-d"))))
                   '("Point (A.txt)" "Point (B.txt)" "Point (B.txt) #id-c" "Seul")))))

(ert-deftest my-completion/debut-fixe-malgre-les-espaces ()
  "Objectif : titres de plusieurs mots.
Attendu   : après « Migration S », la zone complétée commence toujours à « Migration ».
Pourquoi  : sinon la liste se ferme dès le premier espace."
  (with-noeuds test-noeuds
    (with-temp-buffer
      (insert "Voir Migr")
      (let ((debut (my/completion--debut-saisie)))
        (insert "ation S")
        (pcase-let ((`(,beg ,end . ,_) (my/completion--noeuds-capf debut nil)))
          (should (equal (buffer-substring beg end) "Migration S")))))))

(ert-deftest my-completion/selection-devient-texte-du-lien ()
  "Objectif : M-. et M-§ avec du texte sélectionné.
Attendu   : org-roam-node-insert est appelé, avec le filtre de M-. ou sans filtre pour M-§.
Pourquoi  : la sélection reste le texte du lien, comme avant."
  (let (appels)
    (cl-letf (((symbol-function 'org-roam-node-insert)
               (lambda (&optional filtre &rest _) (push filtre appels)))
              ((symbol-function 'use-region-p) (lambda () t)))
      (my/roam-inserer-lien-gtd)
      (my/roam-inserer-lien-tous)
      (should (equal appels '(nil my/completion--noeud-restreint-p))))))

(ert-deftest my-completion/raccourcis ()
  "Objectif : raccourcis de complétion.
Attendu   : M-. et M-§ dans les fichiers Org ; M-/ partout.
Pourquoi  : M-. garde son rôle habituel en dehors des fichiers Org."
  (should (eq (lookup-key org-mode-map (kbd "M-.")) #'my/roam-inserer-lien-gtd))
  (should (eq (lookup-key org-mode-map (kbd "M-§")) #'my/roam-inserer-lien-tous))
  (should (eq (global-key-binding (kbd "M-/")) #'my/completer-mot-gtd)))

;;;; M-/ : mots des fichiers de org-directory

(defmacro with-roamnotes (&rest body)
  (declare (indent 0))
  `(let* ((org-directory (file-name-as-directory (make-temp-file "roamnotes-" t)))
          (my/completion--cache nil))
     (test-write-file org-directory "MesProjets.txt"
                      "* PROJET Programmation :@Bob:\nVoir [[id:757ef4f7-4099][Lien Roam]] et [[roam:AutreNoeud]].\n")
     (test-write-file org-directory "notes.org" "Bibliothèque municipale\n")
     (test-write-file org-directory "image.png" "Photographie\n")
     (test-write-file org-directory "Tmp/journal.txt" "Souterrain\n")
     ,@body))

(ert-deftest my-completion/mots-de-org-directory ()
  "Objectif : mots proposés par M-/.
Attendu   : mots des .txt et .org de la racine ; pas Tmp/, pas image.png, pas le texte ni la cible des liens, pas les mots de moins de 4 lettres.
Pourquoi  : compléter avec son vocabulaire GTD, sans liens Org-roam."
  (with-roamnotes
    (let ((mots (my/completion-mots)))
      (dolist (m '("PROJET" "Programmation" "Voir" "Bibliothèque" "municipale"))
        (should (member m mots)))
      ;; sous-dossiers ignorés, fichiers non Org ignorés
      (should-not (member "Souterrain" mots))
      (should-not (member "Photographie" mots))
      ;; ni liens Org-roam, ni texte des liens
      (dolist (m '("Lien" "Roam" "roam" "AutreNoeud" "757ef4f7"))
        (should-not (member m mots)))
      ;; mots trop courts ignorés
      (should-not (member "et" mots)))))

(ert-deftest my-completion/cache-mis-a-jour ()
  "Objectif : mise à jour de la liste de mots.
Attendu   : après modification de notes.org, « Nouveauté » apparaît et « Bibliothèque » disparaît.
Pourquoi  : la liste est relue quand un fichier change."
  (with-roamnotes
    (should-not (member "Nouveauté" (my/completion-mots)))
    (sleep-for 0.01)
    (with-temp-file (expand-file-name "notes.org" org-directory) (insert "Nouveauté\n"))
    (set-file-times (expand-file-name "notes.org" org-directory)
                    (time-add (current-time) 5))
    (should (member "Nouveauté" (my/completion-mots)))
    (should-not (member "Bibliothèque" (my/completion-mots)))))

(ert-deftest my-completion/capf ()
  "Objectif : source de complétion au point.
Attendu   : pour « Progr », la zone est « Progr » et la seule proposition « Programmation ».
Pourquoi  : base de M-/."
  (with-roamnotes
    (with-temp-buffer
      (insert "Je relis Progr")
      (pcase-let ((`(,debut ,fin ,table . ,_) (my/completion-mots-capf)))
        (should (equal (buffer-substring debut fin) "Progr"))
        (should (equal (all-completions "Progr" table) '("Programmation")))))))

(ert-deftest my-completion/m-slash-seule-source ()
  "Objectif : sources utilisées par M-/.
Attendu   : seulement my/completion-mots-capf, même si le buffer propose Org-roam.
Pourquoi  : M-/ ne doit pas proposer de liens Org-roam."
  (with-roamnotes
    (let (sources)
      (cl-letf (((symbol-function 'completion-at-point)
                 (lambda () (setq sources completion-at-point-functions))))
        (with-temp-buffer
          (setq-local completion-at-point-functions '(org-roam-complete-everywhere))
          (my/completer-mot-gtd)))
      (should (equal sources '(my/completion-mots-capf))))))

(ert-deftest my-completion/m-slash-complete-le-mot ()
  "Objectif : M-/ de bout en bout.
Attendu   : « Biblio » devient « Bibliothèque ».
Pourquoi  : complétion réelle dans un buffer."
  (with-roamnotes
    (with-temp-buffer
      (insert "Biblio")
      (my/completer-mot-gtd)
      (should (equal (buffer-string) "Bibliothèque")))))

(ert-deftest my-completion/defilement-dans-la-liste ()
  "Objectif : M-/, M-. et M-§ quand une liste est ouverte (tableau « defilement »).
Attendu   : liste ouverte par la même touche → élément suivant (corfu-next) ; autre
            liste ou aucune liste → la touche garde sa commande.
Pourquoi  : sinon la touche rouvre la liste sans jamais rien sélectionner."
  (require 'corfu)                         ; bouchon test/stubs/corfu.el
  (with-roamnotes
    (let* ((lignes (test-exemple-table
                    (expand-file-name "completion.org" (test-exemple-dir "poste-de-travail"))
                    "defilement"))
           (mots (my/completion-mots))
           (noeuds (list (cons "Migration" nil))))
      (should lignes)
      (dolist (l lignes)
        (ert-info ((format "%S" l))
          (pcase-let* ((`(,liste ,touche ,commande . ,_) l)
                       (touche (kbd touche))
                       (completion-in-region-mode (not (equal liste "aucune")))
                       (my/completion--liste-roam
                        (pcase liste
                          ("nœuds M-." (cons 'my/roam-inserer-lien-gtd noeuds))
                          ("nœuds M-§" (cons 'my/roam-inserer-lien-tous noeuds))))
                       (completion-in-region--data
                        (list 1 1 (pcase liste
                                    ("mots GTD" mots)
                                    ((or "nœuds M-." "nœuds M-§") noeuds)
                                    (_ '("prologue" "propos")))
                              nil)))
            (should (eq (intern commande)
                        (or (lookup-key corfu-map touche)
                            (lookup-key org-mode-map touche)
                            (global-key-binding touche))))))))))
