;;; test-my-navigation.el -*- lexical-binding: t; -*-
(require 'test-helper)

(ert-deftest my-navigation/raccourcis ()
  "Objectif : raccourcis de navigation.
Attendu   : C-x C-b, C-&, C-é, C-à, C--, M-PgUp et M-g d lancent leur commande ; cua-mode est actif.
Pourquoi  : accès direct aux notes, fenêtres, agenda, Inbox et historique."
  (should (eq (global-key-binding (kbd "C-x C-b")) 'org-roam-node-find))
  (should (eq (global-key-binding (kbd "C-&")) 'windmove-left))
  (should (eq (global-key-binding (kbd "C-é")) 'windmove-right))
  (should (eq (global-key-binding (kbd "C-à")) 'switch-to-agenda))
  (should (eq (global-key-binding (kbd "C--")) 'switch-to-inbox))
  (should (eq (global-key-binding [M-prior]) 'dogears-back))
  (should (eq (global-key-binding (kbd "M-g d")) 'dogears-go))
  (should cua-mode))

(ert-deftest my-navigation/dogears-configure ()
  "Objectif : historique des positions (dogears).
Attendu   : mode actif ; git-commit-mode ignoré ; kill-ring-save mémorise la position.
Pourquoi  : revenir facilement là où on travaillait."
  (should dogears-mode)
  (should (memq 'git-commit-mode dogears-ignore-modes))
  (should (memq 'kill-ring-save dogears-functions)))

(ert-deftest my-navigation/id-introuvable ()
  "Objectif : aller à un nœud par un ID inconnu.
Attendu   : message « Nœud avec l'ID xyz introuvable ».
Pourquoi  : un raccourci vers un nœud supprimé ne doit pas planter."
  (cl-letf (((symbol-function 'org-id-find) (lambda (&rest _) nil)))
    (should (equal (mon/org-goto-fin-noeud-par-id "xyz")
                   (format-message "Nœud avec l'ID %s introuvable" "xyz")))))

(ert-deftest my-navigation/fin-du-noeud-par-id ()
  "Objectif : aller à la fin d'un nœud par son ID.
Attendu   : le curseur arrive juste avant « * B », à la fin du sous-arbre A.
Pourquoi  : C-) ouvre « Points » à l'endroit où l'on ajoute."
  (with-org-buffer "* A\n** A1\ntexte\n* B\n"
    (let ((m (copy-marker (point-min))))
      (cl-letf (((symbol-function 'org-id-find) (lambda (&rest _) m))
                ((symbol-function 'org-goto-marker-or-bmk) #'ignore))
        (mon/org-goto-fin-noeud-par-id "id")
        (should (looking-at-p "\\* B"))))))

(ert-deftest my-navigation/switch-to-inbox ()
  "Objectif : C-- ouvre l'Inbox.
Attendu   : le fichier ouvert est org-default-travail-file.
Pourquoi  : accès direct à la collecte."
  (let ((org-default-travail-file (make-temp-file "inbox-" nil ".txt")))
    (save-window-excursion
      (switch-to-inbox)
      (should (equal buffer-file-name org-default-travail-file))
      (kill-buffer))))

(ert-deftest my-navigation/dogears-hooks-corriges ()
  "Objectif : mémorisation avant de suivre un lien.
Attendu   : dogears-remember dans les hooks des liens Org et de xref ; plus de dogear-remember ; idle 1 s, limite 100.
Pourquoi  : correction : l'ancien nom (sans « s ») levait une erreur à chaque lien suivi."
  (should (memq #'dogears-remember org-follow-link-hook))
  (should (memq #'dogears-remember xref-after-jump-hook))
  (should-not (memq 'dogear-remember org-follow-link-hook))
  (should (eql dogears-idle 1))
  (should (eql dogears-limit 100)))

(ert-deftest my-navigation/switch-to-inboxmail-suit-le-profil ()
  "Objectif : C-ç ouvre l'InboxMail.
Attendu   : le fichier ouvert est org-default-notes-file du profil.
Pourquoi  : correction : l'ancien chemin Windows écrit en dur ne marchait qu'au bureau."
  (let ((org-default-notes-file (make-temp-file "inboxmail-" nil ".txt")))
    (save-window-excursion
      (switch-to-inboxmail)
      (should (equal buffer-file-name org-default-notes-file))
      (kill-buffer))))

(ert-deftest my-navigation/switch-to-mesprojet-suit-le-profil ()
  "Objectif : C-è ouvre MesProjets.txt.
Attendu   : le fichier ouvert est MesProjets.txt de org-directory.
Pourquoi  : même correction : le chemin vient du profil."
  (let ((org-directory (file-name-as-directory (make-temp-file "roam-" t))))
    (with-temp-file (expand-file-name "MesProjets.txt" org-directory) (insert "* PROJET x\n"))
    (save-window-excursion
      (switch-to-mesprojet)
      (should (equal buffer-file-name (expand-file-name "MesProjets.txt" org-directory)))
      (kill-buffer))))

(ert-deftest my-navigation/plus-de-chemin-windows-en-dur ()
  "Objectif : absence de chemin Windows dans my-navigation.el.
Attendu   : aucune occurrence de « c:/Users ».
Pourquoi  : garde-fou contre le retour des chemins écrits en dur."
  (with-temp-buffer
    (insert-file-contents (expand-file-name "lisp/poste-de-travail/my-navigation.el" test-root))
    (should-not (search-forward "c:/Users" nil t))))
