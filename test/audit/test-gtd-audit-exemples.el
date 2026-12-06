;;; test-gtd-audit-exemples.el --- AuditFormel : exemples ok / ko par règle -*- lexical-binding: t; -*-
;;
;; Spécification par l'exemple de l'AuditFormel (docs/ddd/contextes/coeur/audit-gtd.org).
;; Les cas sont dans test/audit/exemples/, lisibles sans Lisp :
;;
;;   rule-<MOTCLE>-<NN>-ok.org   doit donner AUCUNE violation
;;   rule-<MOTCLE>-<NN>-ko.org   doit donner EXACTEMENT UNE violation : celle de la règle
;;
;; Chaque fichier explique son cas dans son en-tête :
;;   # RÈGLE    : la règle illustrée
;;   # OBJECTIF : ce que le cas vérifie
;;   # ATTENDU  : « aucune violation » ou l'identifiant de la règle violée
;;   # POURQUOI : la raison, en français
;;
;; Les dates sont relatives ({{J}}, {{J+8}}, {{J-8}}) et remplacées au lancement
;; des tests : les exemples restent vrais dans le temps.
(require 'test-helper)

(defconst test-audit-exemples (test-exemple-dir "audit"))

(defun test-audit-exemples-fichiers (&optional suffixe)
  "Fichiers d'exemple, éventuellement limités à SUFFIXE (\"ok\" ou \"ko\")."
  (directory-files test-audit-exemples t
                   (format "\\`rule-.*-%s\\.org\\'" (or suffixe "\\(?:ok\\|ko\\)"))))

(defun test-audit-exemples-violations (fichier)
  "Violations (RÈGLE . LIGNE) de FICHIER, dates relatives remplacées."
  (let ((org-directory test-audit-exemples)
        my-variable-all-tag gtd-audit--csv-error gtd-audit--csv-loaded)
    (gtd-audit-load-tags)
    (with-temp-buffer
      (insert (test-exemple-lire fichier))
      (org-mode)
      (mapcar (lambda (v) (cons (cadr v) (line-number-at-pos (car v))))
              (gtd-audit-buffer)))))

(ert-deftest gtd-audit-exemples/csv-des-exemples ()
  "Objectif : le allTag.csv des exemples se lit sans erreur.
Attendu   : pas d'ErreurConfiguration ; @MarieDupont est un TagActeur, Bureau non.
Pourquoi  : sans ce fichier, les exemples sur les tags n'auraient pas de sens."
  (let ((org-directory test-audit-exemples)
        my-variable-all-tag gtd-audit--csv-error gtd-audit--csv-loaded)
    (gtd-audit-load-tags)
    (should-not gtd-audit--csv-error)
    (should (gtd-audit--actor-p "@MarieDupont"))
    (should-not (gtd-audit--actor-p "Bureau"))))

(ert-deftest gtd-audit-exemples/en-tetes-complets ()
  "Objectif : chaque exemple explique son cas (RÈGLE, OBJECTIF, ATTENDU, POURQUOI).
Attendu   : les quatre lignes d'en-tête sont présentes et non vides ; ATTENDU vaut
            « aucune violation » pour un -ok et la RÈGLE elle-même pour un -ko.
Pourquoi  : un humain doit pouvoir vérifier le cas sans lire de Lisp."
  (dolist (f (test-audit-exemples-fichiers))
    (ert-info ((file-name-nondirectory f))
      (dolist (cle '("RÈGLE" "OBJECTIF" "ATTENDU" "POURQUOI"))
        (should (test-exemple-entete f cle)))
      (should (equal (test-exemple-entete f "ATTENDU")
                     (if (string-suffix-p "-ok.org" f)
                         "aucune violation"
                       (test-exemple-entete f "RÈGLE")))))))

(ert-deftest gtd-audit-exemples/conformes-sans-violation ()
  "Objectif : chaque exemple -ok passe l'AuditFormel.
Attendu   : aucune violation.
Pourquoi  : un -ok montre ce que la règle autorise ; une violation serait un faux positif."
  (dolist (f (test-audit-exemples-fichiers "ok"))
    (let ((v (test-audit-exemples-violations f)))
      (ert-info ((format "%s → %S" (file-name-nondirectory f) v))
        (should-not v)))))

(ert-deftest gtd-audit-exemples/non-conformes-une-seule-violation ()
  "Objectif : chaque exemple -ko déclenche sa règle, et seulement elle.
Attendu   : exactement une violation, celle indiquée par « # ATTENDU ».
Pourquoi  : une seule faute par exemple, pour que l'exemple prouve une seule règle."
  (dolist (f (test-audit-exemples-fichiers "ko"))
    (let ((attendue (test-exemple-entete f "ATTENDU"))
          (v (test-audit-exemples-violations f)))
      (ert-info ((format "%s : attendu %s, obtenu %S" (file-name-nondirectory f) attendue v))
        (should (= 1 (length v)))
        (should (equal (caar v) attendue))))))

(ert-deftest gtd-audit-exemples/chaque-regle-codee-a-un-exemple-ko ()
  "Objectif : aucune règle codée dans gtd-audit.el n'est sans exemple non conforme.
Attendu   : chaque identifiant RULE-… du code apparaît comme ATTENDU d'un -ko.
Pourquoi  : coder une règle sans exemple la rendrait invérifiable par un humain."
  (let ((couvertes (mapcar (lambda (f) (test-exemple-entete f "ATTENDU"))
                           (test-audit-exemples-fichiers "ko"))))
    (dolist (r (split-string (gtd-audit-mcp-regles) "\n" t))
      (ert-info (r) (should (member r couvertes))))))

(ert-deftest gtd-audit-exemples/chaque-regle-a-un-exemple-ok ()
  "Objectif : chaque règle illustrée a aussi un exemple conforme.
Attendu   : pour chaque RÈGLE d'un -ko, un -ok existe avec la même RÈGLE.
Pourquoi  : montrer seulement l'interdit ne dit pas ce qui est permis."
  (let ((regles-ok (mapcar (lambda (f) (test-exemple-entete f "RÈGLE"))
                           (test-audit-exemples-fichiers "ok"))))
    (dolist (f (test-audit-exemples-fichiers "ko"))
      (ert-info ((file-name-nondirectory f))
        (should (member (test-exemple-entete f "RÈGLE") regles-ok))))))
