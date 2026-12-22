;;; test-my-org-late.el -*- lexical-binding: t; -*-
(require 'test-helper)

(ert-deftest my-org-late/fichiers-par-defaut ()
  "Objectif : fichiers GTD par défaut.
Attendu   : InboxMail.txt et journal.txt dans org-tmp-directory ; AClasser.txt toujours dans RoamNotes/Tmp/.
Pourquoi  : ce sont l'InboxMail, l'Inbox et le Journal."
  (should (equal org-default-notes-file (concat org-tmp-directory "InboxMail.txt")))
  (should (equal org-default-travail-file (concat org-directory "Tmp/AClasser.txt")))
  (should (equal org-default-point-file (concat org-tmp-directory "journal.txt"))))

(ert-deftest my-org-late/roam-et-drill ()
  "Objectif : réglages Org-roam et org-drill.
Attendu   : org-roam-directory = org-directory, affichage hiérarchique, révisions sur tout le dossier.
Pourquoi  : ces réglages doivent écraser ceux de Doom (phase 2)."
  (should (equal org-roam-directory org-directory))
  (should (equal org-roam-node-display-template "${doom-hierarchy:*}"))
  (should (eq org-drill-scope 'directory)))

(ert-deftest my-org-late/archive-par-fichier-source ()
  "Objectif : emplacement des archives.
Attendu   : Archive/%s_archive.txt:: dans gtd-directory, sans horodatage.
Pourquoi  : un fichier d'archive par fichier source (décision du 2026-12-06)."
  (should (equal org-archive-location (concat gtd-directory "Archive/%s_archive.txt::")))
  ;; même valeur à chaque chargement (plus d'horodatage par session)
  (should-not (string-match-p "[0-9]\\{14\\}" org-archive-location)))

(ert-deftest my-org-late/drill-suit-le-profil ()
  "Objectif : dossier des révisions espacées.
Attendu   : org-drill-directory = org-directory.
Pourquoi  : correction : l'ancien chemin GTD/RoamNotes était faux pour certains profils."
  (should (equal org-drill-directory org-directory)))

(ert-deftest my-org-late/messages-reactives ()
  "Objectif : buffer *Messages*.
Attendu   : message-log-max vaut 1000 après chargement.
Pourquoi  : on garde les messages pour diagnostiquer les erreurs (décision du 2026-12-06)."
  (let ((message-log-max nil))
    (test-load-module "environnement/my-org-late")
    (should (eql message-log-max 1000))))

(ert-deftest my-org-late/agenda-files-uniquement-txt ()
  "Objectif : fichiers de l'agenda.
Attendu   : a.txt et sous/b.txt, pas c.org.
Pourquoi  : l'agenda lit les .txt de RoamNotes, sous-dossiers compris."
  (let ((dir (file-name-as-directory (make-temp-file "roam-" t))))
    (test-write-file dir "a.txt" "* A\n")
    (test-write-file dir "sous/b.txt" "* B\n")
    (test-write-file dir "c.org" "* C\n")
    (let ((org-directory dir) org-agenda-files)
      (load (expand-file-name "lisp/environnement/my-org-late" test-root) nil 'nomessage)
      (should (equal (sort (mapcar #'file-name-nondirectory org-agenda-files) #'string<)
                     '("a.txt" "b.txt"))))
    (load (expand-file-name "lisp/environnement/my-org-late" test-root) nil 'nomessage)))
