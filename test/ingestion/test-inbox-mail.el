;;; test-inbox-mail.el -*- lexical-binding: t; -*-
(require 'test-helper)

(defun test-inbox-csv ()
  (test-write-file (make-temp-file "inbox-" t) "allTag.csv"
                   "@Bob;Bob@X.com;personne\n;vide@x.com;personne\nsans-mail;;tag\n"))

(ert-deftest inbox-mail/decoupe-titre ()
  (should (equal (fab-inbox--split-title "Sujet a@b.com; c@d.fr ")
                 '("Sujet" "a@b.com" "c@d.fr")))
  (should (equal (fab-inbox--split-title "Sujet sans mail") '("Sujet sans mail")))
  (should (equal (fab-inbox--split-title "Écrire à a@b.com demain")
                 '("Écrire à a@b.com demain"))))

(ert-deftest inbox-mail/lecture-csv ()
  (let ((tags (fab-inbox--read-tags (test-inbox-csv))))
    (should (= 2 (hash-table-count tags)))
    (should (equal (gethash "bob@x.com" tags) "@Bob"))
    (should (equal (gethash "vide@x.com" tags) ""))))

(ert-deftest inbox-mail/csv-absent ()
  (should-error (fab-inbox--read-tags "/inexistant/allTag.csv")))

(ert-deftest inbox-mail/titres ()
  (let ((tags (fab-inbox--read-tags (test-inbox-csv))) fab-inbox--changes)
    (with-temp-buffer
      (insert "** TODO Sujet 1 bob@x.com\n"
              "** TODO Sujet 2 vide@x.com\n"
              "** TODO Sujet 3 inconnu@y.fr\n"
              "** TODO Sujet 4\n")
      (fab-inbox--process-headings tags)
      (should (equal (buffer-string)
                     (concat "** DELEGATED Sujet 1 :@Bob:\n"
                             "** NEXT Sujet 2\n"
                             "** NEXT Sujet 3 inconnu@y.fr\n"
                             "** NEXT Sujet 4\n")))
      (should (cl-some (lambda (c) (string-match-p "mail inconnu.*inconnu@y.fr" c))
                       fab-inbox--changes)))))

(ert-deftest inbox-mail/raison-suppression ()
  (should (fab-inbox--delete-reason "#+TITLE: x" nil))
  (should (fab-inbox--delete-reason "Cordialement," nil))
  (should (fab-inbox--delete-reason "sender and know the content is safe.  " nil))
  (should (fab-inbox--delete-reason "" t))
  (should-not (fab-inbox--delete-reason "" nil))
  (should-not (fab-inbox--delete-reason "Texte utile" t)))

(ert-deftest inbox-mail/nettoyage-lignes ()
  (let (fab-inbox--changes)
    (with-temp-buffer
      (insert "#+TITLE: garde (avant le 1er **)\n"
              "** NEXT Sujet\n"
              "*** Body\n"
              "Bonjour Paul,\n\nTexte utile\nCordialement\n"
              "* Output\nCordialement\n")
      (fab-inbox--clean-lines)
      (should (equal (buffer-string)
                     (concat "#+TITLE: garde (avant le 1er **)\n"
                             "** NEXT Sujet\n*** Body\nTexte utile\n"
                             "* Output\nCordialement\n"))))))

(ert-deftest inbox-mail/bodies-vides ()
  (let (fab-inbox--changes)
    (with-temp-buffer
      (insert "** NEXT A\n*** [[outlook:x][lien]]\n**** Body\n"
              "** NEXT B\n*** Body\ncontenu\n")
      (fab-inbox--remove-empty-bodies)
      (should (equal (buffer-string)
                     "** NEXT A\n** NEXT B\n*** Body\ncontenu\n")))))

(ert-deftest inbox-mail/tri-complet ()
  (let ((fab-inbox-alltag-file (test-inbox-csv)))
    (with-temp-buffer
      (insert "** TODO Réunion bob@x.com\n*** Body\nBonjour\nVoir le doc.\n"
              "* Output\n** ancien\n")
      (fab/trie-inbox-mail)
      (let ((s (buffer-string)))
        (should (string-prefix-p "** DELEGATED Réunion :@Bob:\n*** Body\nVoir le doc.\n" s))
        (should (string-match-p "^\\* Output\n\\*\\* OK — " s))
        (should-not (string-match-p "ancien" s))))))

(ert-deftest inbox-mail/tri-erreur-ecrit-echec ()
  (let ((fab-inbox-alltag-file "/inexistant.csv"))
    (with-temp-buffer
      (insert "** TODO X\n")
      (fab/trie-inbox-mail)
      (should (string-match-p "\\*\\* ÉCHEC" (buffer-string)))
      (should (string-match-p "\\*\\* ERREUR : Fichier de tags introuvable" (buffer-string))))))

(ert-deftest inbox-mail/debug ()
  (let ((fab-inbox-debug nil))
    (fab/inbox-toggle-debug)
    (should fab-inbox-debug)
    (fab-inbox--log "trace %d" 7)
    (should (string-match-p "trace 7" (with-current-buffer "*fab-inbox-debug*" (buffer-string))))))

(ert-deftest inbox-mail/feature-nommee-comme-le-fichier ()
  (should (featurep 'inbox-mail))
  (should-not (featurep 'fab-inbox-mail)))
