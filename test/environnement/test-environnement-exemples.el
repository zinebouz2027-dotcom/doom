;;; test-environnement-exemples.el --- Profil d'environnement : spécification par l'exemple -*- lexical-binding: t; -*-
;;
;; Les cas sont dans test/environnement/exemples/, lisibles sans Lisp :
;;   profils.org    un profil (MSYSTEM, MY_ENV) par ligne → dossiers, thème, lecture seule
;;   reglages.org   variables qui dépendent du profil courant
(require 'test-helper)

(defconst test-environnement-exemples (test-exemple-dir "environnement"))

(ert-deftest environnement-exemples/profils ()
  "Objectif : dossiers et comportement de chaque profil du tableau « profils ».
Attendu   : org-directory, org-tmp-directory, thème clair et lecture seule du tableau.
Pourquoi  : la même configuration sert sur Windows et Linux, en perso et au travail
            (voir la colonne « pourquoi »)."
  (dolist (l (test-exemple-table (expand-file-name "profils.org" test-environnement-exemples)
                                 "profils"))
    (pcase-let* ((`(,msystem ,my-env ,org ,tmp ,clair ,ro . ,_) l)
                 (r (test-env-reload (unless (string-empty-p my-env) my-env)
                                     (unless (string-empty-p msystem) msystem))))
      (ert-info ((format "%S → %S" l r))
        (should (equal org (plist-get r :org)))
        (should (equal tmp (plist-get r :tmp)))
        (should (eq (equal clair "oui") (eq (plist-get r :theme) 'doom-one-light)))
        (should (eq (equal ro "oui") (and (plist-get r :ro) t)))))))

(ert-deftest environnement-exemples/reglages ()
  "Objectif : réglages qui dépendent du profil (tableau « reglages »).
Attendu   : chaque variable a la valeur du tableau, dossiers du profil courant compris.
Pourquoi  : ces chemins disent où sont l'Inbox, le Journal, les archives et les bases."
  (test-exemple-verifier-reglages (expand-file-name "reglages.org" test-environnement-exemples)
                                  "reglages"))
