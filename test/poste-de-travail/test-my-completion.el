;;; test-my-completion.el --- Complétion (minibuffer et fichiers) -*- lexical-binding: t; -*-
(require 'test-helper)

(ert-deftest my-completion/ignore-case ()
  (should completion-ignore-case))

;;;; Complétion : recherche approximative à la demande (~motif)

(ert-deftest my-editing/tilde-active-la-recherche-approximative ()
  (should (equal (my/orderless-flex-tilde "~mepr" 0 1) '(orderless-flex . "mepr")))
  (should (equal (my/orderless-flex-tilde "~mepr" 1 2) '(orderless-flex . "mepr"))))

(ert-deftest my-editing/sans-tilde-orderless-par-defaut ()
  (should-not (my/orderless-flex-tilde "mepr" 0 1))
  (should-not (my/orderless-flex-tilde "mes" 0 2))
  (should-not (my/orderless-flex-tilde "~" 0 1))     ; ~ seul : caractère ordinaire
  (should-not (my/orderless-flex-tilde "a~b" 0 1)))

(ert-deftest my-editing/dispatcher-ajoute-quand-orderless-se-charge ()
  (require 'orderless)                     ; bouchon test/stubs/orderless.el
  (should (memq #'my/orderless-flex-tilde orderless-style-dispatchers))
  ;; et une seule fois, même si la config est rechargée
  (add-to-list 'orderless-style-dispatchers #'my/orderless-flex-tilde)
  (should (= 1 (cl-count #'my/orderless-flex-tilde orderless-style-dispatchers))))

(ert-deftest my-editing/flex-trouve-mesprojets-avec-mepr ()
  "Le style flex (celui qu'applique orderless-flex) trouve MesProjets avec mepr."
  (let ((completion-ignore-case t)
        (completion-styles '(flex)))
    (should (member "MesProjets.txt"
                    (completion-all-completions "mepr" '("MesProjets.txt" "Journal.txt") nil 4)))))

;;;; M-. / M-§ : liens Org-roam restreints ou complets

(ert-deftest my-completion/fichiers-restreints ()
  (dolist (f '("/x/RoamNotes/MesProjets.txt" "/x/RoamNotes/ReferenceGeneral.txt"
               "/x/RoamNotes/ReferenceStago.txt" "Reference.txt"))
    (should (my/completion--fichier-restreint-p f)))
  (dolist (f '("/x/RoamNotes/Personnes.txt" "/x/MesProjets.txt.bak" "/x/AReference.txt"
               "/x/ReferenceGeneral.org" nil))
    (should-not (my/completion--fichier-restreint-p f))))

(ert-deftest my-completion/m-point-filtre-les-noeuds ()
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
  (with-roamnotes
    (should-not (member "Nouveauté" (my/completion-mots)))
    (sleep-for 0.01)
    (with-temp-file (expand-file-name "notes.org" org-directory) (insert "Nouveauté\n"))
    (set-file-times (expand-file-name "notes.org" org-directory)
                    (time-add (current-time) 5))
    (should (member "Nouveauté" (my/completion-mots)))
    (should-not (member "Bibliothèque" (my/completion-mots)))))

(ert-deftest my-completion/capf ()
  (with-roamnotes
    (with-temp-buffer
      (insert "Je relis Progr")
      (pcase-let ((`(,debut ,fin ,table . ,_) (my/completion-mots-capf)))
        (should (equal (buffer-substring debut fin) "Progr"))
        (should (equal (all-completions "Progr" table) '("Programmation")))))))

(ert-deftest my-completion/m-slash-seule-source ()
  (with-roamnotes
    (let (sources)
      (cl-letf (((symbol-function 'completion-at-point)
                 (lambda () (setq sources completion-at-point-functions))))
        (with-temp-buffer
          (setq-local completion-at-point-functions '(org-roam-complete-everywhere))
          (my/completer-mot-gtd)))
      (should (equal sources '(my/completion-mots-capf))))))

(ert-deftest my-completion/m-slash-complete-le-mot ()
  (with-roamnotes
    (with-temp-buffer
      (insert "Biblio")
      (my/completer-mot-gtd)
      (should (equal (buffer-string) "Bibliothèque")))))

