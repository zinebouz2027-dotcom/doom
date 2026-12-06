;;; test-poste-exemples.el --- Poste de travail : spécification par l'exemple -*- lexical-binding: t; -*-
;;
;; Les cas sont dans test/poste-de-travail/exemples/, lisibles sans Lisp :
;;   raccourcis.org   touche → commande (global ou fichiers Org)
;;   reglages.org     réglages d'interface et d'édition
;;   completion.org   ~motif, nœuds proposés par M-., mots proposés par M-/ (dossier mots/)
(require 'test-helper)

(defconst test-poste-exemples (test-exemple-dir "poste-de-travail"))
(defun test-poste-fichier (nom) (expand-file-name nom test-poste-exemples))

(ert-deftest poste-exemples/raccourcis ()
  "Objectif : chaque raccourci du tableau « raccourcis ».
Attendu   : la touche lance la commande indiquée, dans la carte indiquée.
Pourquoi  : la référence lisible de tous les raccourcis personnels (colonne « pourquoi »)."
  (test-exemple-verifier-raccourcis (test-poste-fichier "raccourcis.org") "raccourcis"))

(ert-deftest poste-exemples/reglages ()
  "Objectif : réglages d'interface et d'édition (tableau « reglages »).
Attendu   : chaque variable a la valeur du tableau.
Pourquoi  : voir la colonne « pourquoi »."
  (test-exemple-verifier-reglages (test-poste-fichier "reglages.org") "reglages"))

(ert-deftest poste-exemples/recherche-approximative ()
  "Objectif : effet du préfixe ~ dans le minibuffer (tableau « orderless »).
Attendu   : ~motif → recherche approximative sur motif ; sinon rien de spécial.
Pourquoi  : ~mepr trouve MesProjets sans encombrer les recherches exactes."
  (dolist (l (test-exemple-table (test-poste-fichier "completion.org") "orderless"))
    (pcase-let ((`(,saisie ,style ,motif . ,_) l))
      (ert-info ((format "%S" l))
        (should (equal (my/orderless-flex-tilde saisie 0 1)
                       (unless (equal style "(aucun)") (cons (intern style) motif))))))))

(ert-deftest poste-exemples/noeuds-proposes-par-m-point ()
  "Objectif : nœuds Org-roam proposés par M-. (tableau « roam »).
Attendu   : seuls MesProjets.txt et les Reference*.txt sont proposés.
Pourquoi  : insérer vite un lien vers un projet ou une référence, sans le bruit des autres notes."
  (dolist (l (test-exemple-table (test-poste-fichier "completion.org") "roam"))
    (ert-info ((format "%S" l))
      (should (eq (equal (nth 1 l) "oui")
                  (and (my/completion--fichier-restreint-p (concat "/RoamNotes/" (car l))) t))))))

(ert-deftest poste-exemples/mots-proposes-par-m-slash ()
  "Objectif : mots proposés par M-/ avec le dossier d'exemple mots/ (tableau « mots »).
Attendu   : « oui » = le mot est proposé, « non » = il ne l'est pas.
Pourquoi  : M-/ complète avec le vocabulaire de GTD/RoamNotes, sans sous-dossiers,
            sans fichiers non Org et sans liens Org-roam."
  (let* ((org-directory (test-exemple-copier-dossier
                         (test-poste-fichier "mots/") (make-temp-file "mots-" t)))
         (my/completion--cache nil)
         (mots (my/completion-mots)))
    (dolist (l (test-exemple-table (test-poste-fichier "completion.org") "mots"))
      (ert-info ((format "%S" l))
        (should (eq (equal (nth 1 l) "oui") (and (member (car l) mots) t)))))))
