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

(ert-deftest my-completion/m-point-filtre-les-noeuds ()
  "Objectif : filtre transmis à l'insertion de lien.
Attendu   : M-. passe un filtre qui garde MesProjets et ReferenceStago et écarte Personnes ; M-§ ne passe aucun filtre.
Pourquoi  : M-. restreint, M-§ propose tout."
  (let (filtre-recu)
    (cl-letf (((symbol-function 'org-roam-node-insert)
               (lambda (&optional filtre &rest _) (setq filtre-recu filtre)))
              ((symbol-function 'org-roam-node-file) #'identity))
      (my/roam-inserer-lien-gtd)
      (should (functionp filtre-recu))
      (should (funcall filtre-recu "/r/MesProjets.txt"))
      (should (funcall filtre-recu "/r/ReferenceStago.txt"))
      (should-not (funcall filtre-recu "/r/Personnes.txt"))
      (my/roam-inserer-lien-tous)
      (should-not filtre-recu))))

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

(ert-deftest my-completion/m-slash-defile-dans-la-liste ()
  "Objectif : M-/ quand une liste de complétion est ouverte (tableau « defilement »).
Attendu   : liste des mots GTD → mot suivant (corfu-next) ; autre liste ou aucune
            liste → M-/ garde sa commande globale.
Pourquoi  : sinon M-/ rouvre la liste sans jamais sélectionner de mot."
  (require 'corfu)                         ; bouchon test/stubs/corfu.el
  (with-roamnotes
    (let ((lignes (test-exemple-table
                   (expand-file-name "completion.org" (test-exemple-dir "poste-de-travail"))
                   "defilement"))
          (mots (my/completion-mots)))
      (should lignes)
      (dolist (l lignes)
        (ert-info ((format "%S" l))
          (let* ((liste (car l))
                 (completion-in-region-mode (not (equal liste "aucune")))
                 (completion-in-region--data
                  (pcase liste
                    ("mots GTD" (list 1 1 mots nil))
                    ("autre source" (list 1 1 '("prologue" "propos") nil)))))
            (should (eq (intern (nth 1 l))
                        (or (lookup-key corfu-map (kbd "M-/"))
                            (global-key-binding (kbd "M-/")))))))))))
