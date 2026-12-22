;;; test-capture-exemples.el --- Capture et Journal : spécification par l'exemple -*- lexical-binding: t; -*-
;;
;; Les cas sont dans test/capture/exemples/, lisibles sans Lisp :
;;   modeles.org                  tableau des modèles de capture, groupes, M-p, raccourcis
;;   journal-cas-NN-entree/attendu journal avant / après la préparation d'une capture
;;                                (# CIBLE : titres à garantir, ou « capture Sd » pour une vraie capture)
;;   inbox-cas-NN-entree/attendu   Inbox avant / après l'outil MCP capturer (# CAPTURE : modèle | texte)
(require 'test-helper)

(defconst test-capture-exemples (test-exemple-dir "capture"))

(defun test-capture-fichier (nom) (expand-file-name nom test-capture-exemples))

(defun test-capture-cas (prefixe)
  (mapcar (lambda (f) (substring (file-name-nondirectory f) (+ (length prefixe) 5) (+ (length prefixe) 7)))
          (directory-files test-capture-exemples t (format "\\`%s-cas-[0-9][0-9]-entree\\.txt\\'" prefixe))))

(defun test-capture-paire (prefixe cas)
  (list (test-capture-fichier (format "%s-cas-%s-entree.txt" prefixe cas))
        (test-capture-fichier (format "%s-cas-%s-attendu.txt" prefixe cas))))

(defun test-capture-modele (touche) (assoc touche org-capture-templates))

;;;; Tableau des modèles

(ert-deftest capture-exemples/modeles ()
  "Objectif : chaque modèle de capture du tableau « modeles » de modeles.org.
Attendu   : même description, même fichier et titre de destination, même début de
            modèle, même type d'arbre et même pointage que dans le tableau.
Pourquoi  : le tableau est la référence lisible des captures (voir sa colonne « pourquoi »)."
  (dolist (l (test-exemple-table (test-capture-fichier "modeles.org") "modeles"))
    (pcase-let* ((`(,touche ,desc ,fichier ,titre ,debut ,arbre ,pointage ,_) l)
                 (m (test-capture-modele touche))
                 (cible (nth 3 m)) (options (nthcdr 5 m)))
      (ert-info ((format "%S" l))
        (should m)
        (should (equal desc (nth 1 m)))
        (should (eq (nth 1 cible)
                    (cdr (assoc fichier '(("inbox" . org-default-travail-file)
                                          ("journal" . org-default-point-file)
                                          ("inbox-perso" . org-default-perso-travail-file)
                                          ("journal-perso" . org-default-perso-point-file))))))
        (should (equal (nth 2 cible) (unless (equal titre "—") titre)))
        (should (string-prefix-p debut (nth 4 m)))
        (should (equal (plist-get options :tree-type) (and (equal arbre "semaine") 'week)))
        (should (eq (and (plist-get options :clock-in) t) (equal pointage "oui")))))))

(ert-deftest capture-exemples/tous-les-modeles-sont-decrits ()
  "Objectif : aucun modèle de capture n'échappe au tableau.
Attendu   : chaque touche de org-capture-templates est dans « modeles » ou « groupes ».
Pourquoi  : un modèle ajouté sans être décrit ne serait pas vérifiable."
  (let ((decrites (mapcar #'car (append (test-exemple-table (test-capture-fichier "modeles.org") "modeles")
                                        (test-exemple-table (test-capture-fichier "modeles.org") "groupes")))))
    (dolist (m org-capture-templates)
      (ert-info ((car m)) (should (member (car m) decrites))))))

(ert-deftest capture-exemples/groupes ()
  "Objectif : entrées de groupe du menu de capture.
Attendu   : tableau « groupes » : T = Personnes, S = Suivi, P = Perso, sans modèle propre.
Pourquoi  : un groupe n'est qu'un sous-menu qui rassemble des touches à 2 lettres."
  (dolist (l (test-exemple-table (test-capture-fichier "modeles.org") "groupes"))
    (ert-info ((car l))
      (should (equal (test-capture-modele (car l)) (list (car l) (nth 1 l)))))))

(ert-deftest capture-exemples/coller-personnes ()
  "Objectif : M-p transforme une liste Outlook en liens Org-roam.
Attendu   : tableau « personnes » (les « ; » du résultat séparent les lignes).
Pourquoi  : saisir les participants d'une réunion sans retaper les noms."
  (dolist (l (test-exemple-table (test-capture-fichier "modeles.org") "personnes"))
    (ert-info ((format "%S" l))
      (cl-letf (((symbol-function 'gui-get-selection) (lambda (&rest _) nil)))
        (with-temp-buffer
          (let ((kill-ring (list (car l))))
            (fpe-paste-personnes)
            (should (equal (buffer-string)
                           (string-join (test-exemple-liste (nth 1 l)) "\n")))))))))

(ert-deftest capture-exemples/raccourcis ()
  "Objectif : raccourcis de la capture.
Attendu   : tableau « raccourcis » de modeles.org.
Pourquoi  : accès direct depuis n'importe quel buffer."
  (dolist (l (test-exemple-table (test-capture-fichier "modeles.org") "raccourcis"))
    (ert-info ((car l))
      (should (eq (global-key-binding (kbd (car l))) (intern (nth 1 l)))))))

;;;; Journal : titres de destination et vraie capture

(ert-deftest capture-exemples/journal ()
  "Objectif : préparer le journal avant une capture (cas journal-cas-NN).
Attendu   : journal-cas-NN-entree.txt devient journal-cas-NN-attendu.txt.
Pourquoi  : les titres manquants sont créés pour que la capture ne soit jamais refusée ;
            voir l'en-tête de chaque cas (création, niveau 2, titre existant, chemin, capture réelle)."
  (should (test-capture-cas "journal"))
  (dolist (cas (test-capture-cas "journal"))
    (pcase-let* ((`(,entree ,attendu) (test-capture-paire "journal" cas))
                 (cible (test-exemple-entete entree "CIBLE"))
                 (dir (file-name-as-directory (make-temp-file "journal-" t)))
                 (org-directory dir)
                 (org-default-point-file (expand-file-name "journal.txt" dir)))
      (with-temp-file org-default-point-file
        (insert (test-exemple-sans-commentaires (test-exemple-lire entree))))
      (unwind-protect
          (if (equal cible "capture Sd")
              (progn (require 'org-capture) (require 'org-clock)
                     (let ((org-clock-persist nil))
                       (org-capture nil "Sd")
                       (when (org-clocking-p) (org-clock-out nil t))
                       (org-capture-finalize)
                       (when (org-clocking-p) (org-clock-out nil t))))
            (my/capture-assurer-olp org-default-point-file (split-string cible " *> *")))
        (let ((b (find-buffer-visiting org-default-point-file)))
          (when b (with-current-buffer b (set-buffer-modified-p nil)) (kill-buffer b))))
      (let ((obtenu (with-temp-buffer (insert-file-contents org-default-point-file) (buffer-string))))
        (ert-info ((format "cas %s — %s\n--- obtenu ---\n%s" cas
                           (test-exemple-entete entree "OBJECTIF") obtenu))
          (should (test-exemple-conforme-p (test-exemple-lire attendu) obtenu)))))))

(ert-deftest capture-exemples/journal-fichier-absent ()
  "Objectif : capture alors que le fichier journal n'existe pas encore.
Attendu   : le fichier est créé avec « * Journal ».
Pourquoi  : premier usage sur un nouveau poste : rien ne doit bloquer la capture."
  (let* ((dir (file-name-as-directory (make-temp-file "journal-" t)))
         (org-directory dir)
         (org-default-point-file (expand-file-name "Tmp/journal.txt" dir)))
    (my/capture--avant-cible '(file+olp+datetree org-default-point-file "Journal"))
    (should (equal "* Journal\n" (with-temp-buffer (insert-file-contents org-default-point-file)
                                                   (buffer-string))))
    (kill-buffer (find-buffer-visiting org-default-point-file))))

;;;; Inbox : outil MCP capturer

(ert-deftest capture-exemples/inbox-mcp ()
  "Objectif : collecte dans l'Inbox par l'outil MCP capturer (cas inbox-cas-NN).
Attendu   : inbox-cas-NN-entree.txt devient inbox-cas-NN-attendu.txt.
Pourquoi  : t range un TODO, n une NEXT, sous « Inbox », avec l'heure de capture ;
            le texte est ramené à une ligne propre (voir l'en-tête de chaque cas)."
  (should (test-capture-cas "inbox"))
  (dolist (cas (test-capture-cas "inbox"))
    (pcase-let* ((`(,entree ,attendu) (test-capture-paire "inbox" cas))
                 (`(,modele ,texte) (split-string (test-exemple-entete entree "CAPTURE") " *| *"))
                 (texte (replace-regexp-in-string "\\\\n" "\n" texte t t)))
      (with-mcp-gtd
        (with-temp-file org-default-travail-file
          (insert (test-exemple-sans-commentaires (test-exemple-lire entree))))
        (gtd-saisie-mcp-capturer modele texte)
        (let ((obtenu (test-mcp-contenu "Tmp/AClasser.txt")))
          (ert-info ((format "cas %s\n--- obtenu ---\n%s" cas obtenu))
            (should (test-exemple-conforme-p (test-exemple-lire attendu) obtenu))))))))
