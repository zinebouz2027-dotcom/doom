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
