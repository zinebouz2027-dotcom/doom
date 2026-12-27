;;; test-inbox-mail.el -*- lexical-binding: t; -*-
(require 'test-helper)

(defun test-inbox-csv ()
  (test-write-file (make-temp-file "inbox-" t) "allTag.csv"
                   "@Bob;Bob@X.com;personne\n;vide@x.com;personne\nsans-mail;;tag\n"))

(ert-deftest inbox-mail/decoupe-titre ()
  "Objectif : séparer le sujet des adresses en fin de titre.
Attendu   : « Sujet a@b.com; c@d.fr » → sujet + 2 adresses ; sans adresse → titre seul ; adresse au milieu du titre → titre inchangé.
Pourquoi  : seules les adresses en FIN de titre sont des destinataires."
  (should (equal (fab-inbox--split-title "Sujet a@b.com; c@d.fr ")
                 '("Sujet" "a@b.com" "c@d.fr")))
  (should (equal (fab-inbox--split-title "Sujet sans mail") '("Sujet sans mail")))
  (should (equal (fab-inbox--split-title "Écrire à a@b.com demain")
                 '("Écrire à a@b.com demain"))))

(ert-deftest inbox-mail/lecture-csv ()
  "Objectif : table mail → tag tirée de allTag.csv.
Attendu   : 2 adresses ; bob@x.com (en minuscules) → @Bob ; vide@x.com → tag vide ; la ligne sans mail est ignorée.
Pourquoi  : la recherche des adresses ne tient pas compte des majuscules."
  (let ((tags (fab-inbox--read-tags (test-inbox-csv))))
    (should (= 2 (hash-table-count tags)))
    (should (equal (gethash "bob@x.com" tags) "@Bob"))
    (should (equal (gethash "vide@x.com" tags) ""))))

(ert-deftest inbox-mail/csv-absent ()
  "Objectif : allTag.csv absent.
Attendu   : erreur.
Pourquoi  : sans la liste des personnes, le tri ne peut pas qualifier les mails."
  (should-error (fab-inbox--read-tags "/inexistant/allTag.csv")))

(ert-deftest inbox-mail/titres ()
  "Objectif : qualification des titres.
Attendu   : adresse connue → DELEGATED :@Bob: ; adresse au tag vide → NEXT, adresse retirée ; adresse inconnue → NEXT, adresse conservée et signalée ; sans adresse → NEXT.
Pourquoi  : un mail confié à une personne connue est une délégation, sinon c'est une action à moi."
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
  "Objectif : raison d'effacer une ligne du Body.
Attendu   : #+TITLE, « Cordialement » et la bannière EXTERNAL sont effacés ; une ligne vide l'est seulement dans un Body ; un texte utile ne l'est jamais.
Pourquoi  : on garde le contenu utile et on retire le bruit des mails."
  (should (fab-inbox--delete-reason "#+TITLE: x" nil))
  (should (fab-inbox--delete-reason "Cordialement," nil))
  (should (fab-inbox--delete-reason "sender and know the content is safe.  " nil))
  (should (fab-inbox--delete-reason "" t))
  (should-not (fab-inbox--delete-reason "" nil))
  (should-not (fab-inbox--delete-reason "Texte utile" t)))

(ert-deftest inbox-mail/formules-de-politesse ()
  "Objectif : distinguer une formule de politesse d'une phrase utile.
Attendu   : une ligne réduite à la formule est effacée ; toute autre ligne est conservée.
Pourquoi  : « Merci de renvoyer le devis » est une demande, pas du bruit (INV-INB-9)."
  (let ((case-fold-search nil))
    (dolist (l '("Bonjour" "Bonjour," "Bonjour Paul," "Bonjour Jean-Paul Martin !"
                 "Bonjour M. Martin," "Bonjour à toutes et à tous," "Bonjour tout le monde,"
                 "Merci" "Merci !" "Merci beaucoup." "Merci d'avance," "Merci d’avance"
                 "Merci par avance." "Merci Paul." "Merci et bonne journée"))
      (ert-info (l) (should (fab-inbox--delete-reason l t))))
    (dolist (l '("Bonjour, la réunion est déplacée au 12." "Bonjour Paul, peux-tu relire ?"
                 "Bonjour le devis est signé" "Merci de renvoyer le devis avant vendredi."
                 "Merci Paul de valider le plan" "Merci pour ton retour sur le budget"
                 "Peux-tu relire le plan ? Merci"))
      (ert-info (l) (should-not (fab-inbox--delete-reason l t))))))

(ert-deftest inbox-mail/nettoyage-lignes ()
  "Objectif : nettoyage du Body.
Attendu   : « Bonjour Paul, », la ligne vide et « Cordialement » disparaissent ; la ligne avant le premier titre et la section Output ne sont pas touchées.
Pourquoi  : le nettoyage s'arrête à « * Output » et ne touche pas l'en-tête du fichier."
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
  "Objectif : suppression des Body vides.
Attendu   : le Body vide de A et son titre parent (niveau 3) disparaissent ; le Body non vide de B reste.
Pourquoi  : un Body vide n'apporte rien."
  (let (fab-inbox--changes)
    (with-temp-buffer
      (insert "** NEXT A\n*** [[outlook:x][lien]]\n**** Body\n"
              "** NEXT B\n*** Body\ncontenu\n")
      (fab-inbox--remove-empty-bodies)
      (should (equal (buffer-string)
                     "** NEXT A\n** NEXT B\n*** Body\ncontenu\n")))))

(ert-deftest inbox-mail/tri-complet ()
  "Objectif : tri de bout en bout.
Attendu   : DELEGATED :@Bob:, Body nettoyé, section « * Output » réécrite avec « OK — » ; l'ancien compte rendu disparaît.
Pourquoi  : le tri assemble toutes les étapes et laisse un compte rendu."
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
  "Objectif : tri avec un allTag.csv introuvable.
Attendu   : Output contient « ÉCHEC » et « ERREUR : Fichier de tags introuvable ».
Pourquoi  : une erreur ne doit jamais laisser le fichier sans compte rendu."
  (let ((fab-inbox-alltag-file "/inexistant.csv"))
    (with-temp-buffer
      (insert "** TODO X\n")
      (fab/trie-inbox-mail)
      (should (string-match-p "\\*\\* ÉCHEC" (buffer-string)))
      (should (string-match-p "\\*\\* ERREUR : Fichier de tags introuvable" (buffer-string))))))

(ert-deftest inbox-mail/debug ()
  "Objectif : mode debug du tri.
Attendu   : la bascule active le debug et la trace « trace 7 » apparaît dans *fab-inbox-debug*.
Pourquoi  : pour comprendre un tri inattendu."
  (let ((fab-inbox-debug nil))
    (fab/inbox-toggle-debug)
    (should fab-inbox-debug)
    (fab-inbox--log "trace %d" 7)
    (should (string-match-p "trace 7" (with-current-buffer "*fab-inbox-debug*" (buffer-string))))))

(ert-deftest inbox-mail/feature-nommee-comme-le-fichier ()
  "Objectif : nom de fonctionnalité du module.
Attendu   : inbox-mail est fournie ; fab-inbox-mail ne l'est plus.
Pourquoi  : correction : le nom doit correspondre au fichier inbox-mail.el."
  (should (featurep 'inbox-mail))
  (should-not (featurep 'fab-inbox-mail)))
