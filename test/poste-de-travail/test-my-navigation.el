;;; test-my-navigation.el -*- lexical-binding: t; -*-
(require 'test-helper)

(ert-deftest my-navigation/raccourcis ()
  (should (eq (global-key-binding (kbd "C-x C-b")) 'org-roam-node-find))
  (should (eq (global-key-binding (kbd "C-&")) 'windmove-left))
  (should (eq (global-key-binding (kbd "C-é")) 'windmove-right))
  (should (eq (global-key-binding (kbd "C-à")) 'switch-to-agenda))
  (should (eq (global-key-binding (kbd "C--")) 'switch-to-inbox))
  (should (eq (global-key-binding [M-prior]) 'dogears-back))
  (should (eq (global-key-binding (kbd "M-g d")) 'dogears-go))
  (should cua-mode))

(ert-deftest my-navigation/dogears-configure ()
  (should dogears-mode)
  (should (memq 'git-commit-mode dogears-ignore-modes))
  (should (memq 'kill-ring-save dogears-functions)))

(ert-deftest my-navigation/id-introuvable ()
  (cl-letf (((symbol-function 'org-id-find) (lambda (&rest _) nil)))
    (should (equal (mon/org-goto-fin-noeud-par-id "xyz")
                   (format-message "Nœud avec l'ID %s introuvable" "xyz")))))

(ert-deftest my-navigation/fin-du-noeud-par-id ()
  (with-org-buffer "* A\n** A1\ntexte\n* B\n"
    (let ((m (copy-marker (point-min))))
      (cl-letf (((symbol-function 'org-id-find) (lambda (&rest _) m))
                ((symbol-function 'org-goto-marker-or-bmk) #'ignore))
        (mon/org-goto-fin-noeud-par-id "id")
        (should (looking-at-p "\\* B"))))))

(ert-deftest my-navigation/switch-to-inbox ()
  (let ((org-default-notes-file (make-temp-file "inbox-" nil ".txt")))
    (save-window-excursion
      (switch-to-inbox)
      (should (equal buffer-file-name org-default-notes-file))
      (kill-buffer))))

(ert-deftest my-navigation/dogears-hooks-corriges ()
  (should (memq #'dogears-remember org-follow-link-hook))
  (should (memq #'dogears-remember xref-after-jump-hook))
  (should-not (memq 'dogear-remember org-follow-link-hook))
  (should (eql dogears-idle 1))
  (should (eql dogears-limit 100)))

(ert-deftest my-navigation/switch-to-inboxmail-suit-le-profil ()
  (let ((org-default-notes-file (make-temp-file "inboxmail-" nil ".txt")))
    (save-window-excursion
      (switch-to-inboxmail)
      (should (equal buffer-file-name org-default-notes-file))
      (kill-buffer))))

(ert-deftest my-navigation/switch-to-mesprojet-suit-le-profil ()
  (let ((org-directory (file-name-as-directory (make-temp-file "roam-" t))))
    (with-temp-file (expand-file-name "MesProjets.txt" org-directory) (insert "* PROJET x\n"))
    (save-window-excursion
      (switch-to-mesprojet)
      (should (equal buffer-file-name (expand-file-name "MesProjets.txt" org-directory)))
      (kill-buffer))))

(ert-deftest my-navigation/plus-de-chemin-windows-en-dur ()
  (with-temp-buffer
    (insert-file-contents (expand-file-name "lisp/poste-de-travail/my-navigation.el" test-root))
    (should-not (search-forward "c:/Users" nil t))))
