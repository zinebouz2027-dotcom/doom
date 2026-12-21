;;; test-versionnement-exemples.el --- Versionnement : spécification par l'exemple -*- lexical-binding: t; -*-
;;
;; Les scénarios sont dans test/versionnement/exemples/scenarios.org, lisibles sans Lisp.
(require 'test-helper)

(defconst test-versionnement-exemples (test-exemple-dir "versionnement"))

(defun test-versionnement-jouer (racine sauvegardes attente)
  "Joue un scénario ; renvoie (NOMBRE-DE-COMMITS . CONTENU-DU-DERNIER-COMMIT)."
  (let* ((repo (test-git-repo))
         (f (expand-file-name "note.txt" repo))
         (my/autocommit-roots (when (equal racine "hors")
                                (list (make-temp-file "ailleurs-" t)))))
    (with-current-buffer (find-file-noselect f)
      (dolist (contenu sauvegardes)
        (erase-buffer) (insert contenu "\n")
        (let ((after-save-hook nil)) (save-buffer))
        (my/autocommit-after-save)
        (when (equal attente "oui") (should (my/autocommit-attendre 20))))
      (kill-buffer))
    (should (my/autocommit-attendre 20))
    (cons (test-git-count repo)
          (with-temp-buffer
            (when (zerop (call-process "git" nil t nil "-C" repo "show" "HEAD:note.txt"))
              (string-trim (buffer-string)))))))

(ert-deftest versionnement-exemples/scenarios ()
  "Objectif : chaque scénario du tableau « scenarios ».
Attendu   : le nombre de commits et le contenu du dernier commit du tableau.
Pourquoi  : la sauvegarde ne bloque jamais, rien n'est perdu, et on ne crée pas de commit
            inutile (voir la colonne « pourquoi »)."
  (dolist (l (test-exemple-table (expand-file-name "scenarios.org" test-versionnement-exemples)
                                 "scenarios"))
    (pcase-let* ((`(,nom ,racine ,sauvegardes ,attente ,commits ,dernier . ,_) l)
                 (r (test-versionnement-jouer racine (test-exemple-liste sauvegardes) attente))
                 (`(,mini ,maxi) (mapcar #'string-to-number (split-string commits "-"))))
      (ert-info ((format "%s → %S" nom r))
        (should (<= mini (car r) (or maxi mini)))
        (should (equal (cdr r) (unless (equal dernier "—") dernier)))))))

(defun test-versionnement-message (style avant apres)
  "Lignes non vides du message créé quand note.txt passe des lignes AVANT à APRES."
  (let* ((repo (test-git-repo))
         (f (expand-file-name "note.txt" repo))
         (my/autocommit-style style))
    (dolist (lignes (list avant apres))
      (with-temp-file f (dolist (l lignes) (insert l "\n")))
      (my/autocommit-lancer repo)
      (should (my/autocommit-attendre 20)))
    (split-string (test-git-message repo) "\n" t "[ \t]+")))

(ert-deftest versionnement-exemples/messages ()
  "Objectif : chaque cas du tableau « messages ».
Attendu   : le message du commit est exactement celui du tableau.
Pourquoi  : un message court qui dit ce qui a changé (voir la colonne « pourquoi »)."
  (dolist (l (test-exemple-table (expand-file-name "messages.org" test-versionnement-exemples)
                                 "messages"))
    (pcase-let ((`(,cas ,style ,avant ,apres ,message . ,_) l))
      (ert-info (cas)
        (should (equal (test-versionnement-message (intern style)
                                                   (test-exemple-liste avant)
                                                   (test-exemple-liste apres))
                       (test-exemple-liste message)))))))

(ert-deftest versionnement-exemples/reglages ()
  "Objectif : réglages par défaut du message.
Attendu   : les valeurs du tableau « reglages ».
Pourquoi  : le message reste court sans rien configurer."
  (test-exemple-verifier-reglages
   (expand-file-name "reglages.org" test-versionnement-exemples) "reglages"))
