;;; test-mcp-exemples.el --- Couche MCP : spécification par l'exemple -*- lexical-binding: t; -*-
;;
;; Les cas sont dans test/mcp/exemples/, lisibles sans Lisp :
;;   requetes.org   catalogue des serveurs, réponses attendues des outils de lecture,
;;                  refus attendus (erreurs d'outil)
;;   roamnotes/     org-directory d'exemple (MesProjets.txt, allTag.csv, Tmp/…)
;;   espaces/       espaces perso et pro du serveur gtd-tags
;; Les outils sont appelés comme le ferait un client MCP : par leur nom (:id) et
;; leurs paramètres nommés.
(require 'test-helper)

(defconst test-mcp-exemples (test-exemple-dir "mcp"))
(defconst test-mcp-requetes (expand-file-name "requetes.org" test-mcp-exemples))

(defmacro with-mcp-exemples (&rest body)
  "BODY avec les fichiers d'exemple copiés (dates relatives remplacées) et tous les
serveurs enregistrés (bouchon de mcp-server-lib)."
  (declare (indent 0))
  `(let* ((racine (file-name-as-directory (make-temp-file "mcp-exemples-" t)))
          (org-directory (test-exemple-copier-dossier
                          (expand-file-name "roamnotes/" test-mcp-exemples)
                          (expand-file-name "roamnotes/" racine)))
          (gtd-directory org-directory)
          (org-agenda-files (list (expand-file-name "MesProjets.txt" org-directory)
                                  (expand-file-name "Tmp/AClasser.txt" org-directory)))
          (org-default-travail-file (expand-file-name "Tmp/AClasser.txt" org-directory))
          (org-default-notes-file (expand-file-name "Tmp/InboxMail.txt" org-directory))
          (fab-inbox-alltag-file (expand-file-name "allTag.csv" org-directory))
          (gtd-revue-mcp-weekly-dir (expand-file-name "WeeklyReview/" org-directory))
          (gtd-tags-mcp-espaces
           (list (cons "perso" (test-exemple-copier-dossier
                                (expand-file-name "espaces/perso/" test-mcp-exemples)
                                (expand-file-name "perso/" racine)))
                 (cons "pro" (test-exemple-copier-dossier
                              (expand-file-name "espaces/pro/" test-mcp-exemples)
                              (expand-file-name "pro/" racine)))))
          (make-backup-files nil)
          my-variable-all-tag gtd-audit--csv-error gtd-audit--csv-loaded)
     (gtd-audit-load-tags)
     (mcp-gtd-activer-tous t)
     (unwind-protect (progn ,@body)
       (mcp-gtd-desactiver-tous))))

(defun test-mcp-parametres (cellule)
  "« tag=@Bob, espace=tous » → ((\"tag\" . \"@Bob\") (\"espace\" . \"tous\"))."
  (unless (string-empty-p cellule)
    (mapcar (lambda (p) (let ((i (string-search "=" p)))
                          (cons (string-trim (substring p 0 i)) (string-trim (substring p (1+ i))))))
            (split-string cellule "," t "[ \t]+"))))

(defun test-mcp-appeler (serveur outil parametres)
  "Appelle l'OUTIL du SERVEUR comme un client MCP : par son nom et ses PARAMETRES nommés."
  (let* ((spec (cl-find outil (plist-get (gethash serveur mcp-stub-serveurs) :tools)
                        :key (lambda (s) (plist-get (cdr s) :id)) :test #'equal))
         (fn (car spec))
         (noms (mapcar #'symbol-name (help-function-arglist fn t))))
    (unless spec (error "Outil %s/%s introuvable" serveur outil))
    (apply fn (mapcar (lambda (n) (or (cdr (assoc n parametres)) "")) noms))))

(ert-deftest mcp-exemples/catalogue ()
  "Objectif : serveurs, mode et outils du tableau « catalogue ».
Attendu   : chaque serveur expose exactement ces outils ; seul gtd-saisie écrit.
Pourquoi  : le client IA ne voit que ces outils ; un seul interrupteur couvre toute écriture."
  (with-mcp-exemples
    (dolist (l (test-exemple-table test-mcp-requetes "catalogue"))
      (pcase-let* ((`(,serveur ,mode ,outils . ,_) l)
                   (specs (plist-get (gethash serveur mcp-stub-serveurs) :tools)))
        (ert-info ((format "%S" l))
          (should (equal (test-exemple-liste outils)
                         (mapcar (lambda (s) (plist-get (cdr s) :id)) specs)))
          (dolist (s specs)
            (should (eq (and (plist-get (cdr s) :read-only) t) (equal mode "lecture")))))))))

(ert-deftest mcp-exemples/reponses ()
  "Objectif : réponse de chaque outil de lecture du tableau « requetes ».
Attendu   : la réponse contient chaque morceau de « doit contenir » et aucun de
            « ne doit pas contenir ».
Pourquoi  : voir la colonne « pourquoi » : périmètre, ExclusionToReview, TagActeur /
            TagContributeur, héritage des tags, déclaration dans allTag.csv…"
  (with-mcp-exemples
    (dolist (l (test-exemple-table test-mcp-requetes "requetes"))
      (pcase-let* ((`(,serveur ,outil ,params ,oui ,non . ,_) l)
                   (reponse (test-mcp-appeler serveur outil (test-mcp-parametres params))))
        (ert-info ((format "%s/%s %s\n--- réponse ---\n%s" serveur outil params reponse))
          (dolist (m (test-exemple-liste oui)) (should (string-search m reponse)))
          (dolist (m (test-exemple-liste non)) (should-not (string-search m reponse))))))))

(ert-deftest mcp-exemples/refus ()
  "Objectif : demandes refusées du tableau « refus ».
Attendu   : chaque appel lève une erreur d'outil MCP (renvoyée au client).
Pourquoi  : aucun fichier hors du périmètre, aucun paramètre vide ou inconnu."
  (with-mcp-exemples
    (dolist (l (test-exemple-table test-mcp-requetes "refus"))
      (pcase-let ((`(,serveur ,outil ,params . ,_) l))
        (ert-info ((format "%S" l))
          (should-error (test-mcp-appeler serveur outil (test-mcp-parametres params))
                        :type 'mcp-server-lib-tool-error))))))
