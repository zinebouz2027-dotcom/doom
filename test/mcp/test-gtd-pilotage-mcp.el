;;; test-gtd-pilotage-mcp.el --- Serveur MCP gtd-pilotage -*- lexical-binding: t; -*-
(require 'test-helper)

(ert-deftest gtd-pilotage-mcp/lister-projets ()
  "Objectif : outil lister_projets.
Attendu   : « Projet actif|A|actif|<date> » et « Projet sans action|…|aucune| » ; 2 lignes.
Pourquoi  : chaque PROJET avec sa priorité, son BilanProjet et sa DEADLINE."
  (with-mcp-gtd
    (let ((r (gtd-pilotage-mcp-lister-projets)))
      (should (string-match-p "^MesProjets\\.txt|Projet actif|A|actif|<" r))
      (should (string-match-p "^MesProjets\\.txt|Projet sans action|[A-D]?|aucune|$" r))
      (should (= 2 (length (split-string r "\n")))))))

(ert-deftest gtd-pilotage-mcp/actions-par-acteur ()
  "Objectif : outil actions_par_acteur avec Bob, @Bob ou « @Bob ».
Attendu   : « Faire relire » (TagActeur, date) et « Agir avec Bob » (TagContributeur) ; jamais « Secret ».
Pourquoi  : @ facultatif ; responsable et contributeur distingués ; ExclusionToReview."
  (with-mcp-gtd
    (dolist (tag '("Bob" "@Bob" " @Bob "))
      (let ((r (gtd-pilotage-mcp-actions-par-acteur tag)))
        (should (string-match-p "^DELEGATED|Faire relire|TagActeur|<[^|]+>||MesProjets\\.txt$" r))
        (should (string-match-p "^NEXT|Agir avec Bob|TagContributeur|||MesProjets\\.txt$" r))
        (should-not (string-match-p "Secret" r))))))

(ert-deftest gtd-pilotage-mcp/actions-acteur-inconnu-ou-vide ()
  "Objectif : personne inconnue ou tag vide.
Attendu   : « Aucune action ouverte pour @Zoe… » ; « @ » seul est refusé.
Pourquoi  : réponse explicite ; paramètre vide refusé."
  (with-mcp-gtd
    (should (string-prefix-p "Aucune action ouverte pour @Zoe"
                             (gtd-pilotage-mcp-actions-par-acteur "Zoe")))
    (should-error (gtd-pilotage-mcp-actions-par-acteur "@") :type 'mcp-server-lib-tool-error)))

(ert-deftest gtd-pilotage-mcp/actions-terminees-ignorees ()
  "Objectif : actions terminées.
Attendu   : la WAITING est listée, le DONE non.
Pourquoi  : seules les actions ouvertes intéressent le suivi."
  (with-mcp-gtd
    (with-temp-file (expand-file-name "MesProjets.txt" org-directory)
      (insert test-mcp-todo "* DONE Fini :@Bob:\n* WAITING Réponse :@Bob:\n"))
    (let ((r (gtd-pilotage-mcp-actions-par-acteur "Bob")))
      (should (string-match-p "^WAITING|Réponse|TagActeur" r))
      (should-not (string-match-p "Fini" r)))))

(ert-deftest gtd-pilotage-mcp/chercher-tag ()
  "Objectif : outil chercher_tag.
Attendu   : recherche sans majuscules dans le tag et le mail ; « Aucun tag trouvé. » sinon ; texte vide = 3 lignes.
Pourquoi  : retrouver le tag d'une personne."
  (with-mcp-gtd
    (should (equal "@Alice;alice@x.com;personne" (gtd-pilotage-mcp-chercher-tag "ALICE")))
    (should (equal "@Bob;bob@x.com;personne" (gtd-pilotage-mcp-chercher-tag "bob@")))
    (should (equal "Aucun tag trouvé." (gtd-pilotage-mcp-chercher-tag "zzz")))
    (should (= 3 (length (split-string (gtd-pilotage-mcp-chercher-tag "") "\n"))))))

(ert-deftest gtd-pilotage-mcp/chercher-tag-sans-csv ()
  "Objectif : chercher_tag sans allTag.csv.
Attendu   : erreur d'outil.
Pourquoi  : ErreurConfiguration signalée au client."
  (with-mcp-gtd
    (delete-file (expand-file-name "allTag.csv" org-directory))
    (gtd-audit-load-tags)
    (should-error (gtd-pilotage-mcp-chercher-tag "bob") :type 'mcp-server-lib-tool-error)))

(ert-deftest gtd-pilotage-mcp/vue-agenda ()
  "Objectif : outil vue_agenda ea.
Attendu   : texte de la vue avec les projets ou actions ; pas « Secret » ; le buffer temporaire est supprimé.
Pourquoi  : l'IA lit la même vue que l'utilisatrice, sans les notes de réunion."
  (with-mcp-gtd
    (let ((r (gtd-pilotage-mcp-vue-agenda "ea")))
      (should (stringp r))
      (should (string-match-p "Faire relire\\|Agir avec Bob\\|Projet" r))
      (should-not (string-match-p "Secret" r))
      (should-not (get-buffer "*gtd-mcp-agenda*")))))

(ert-deftest gtd-pilotage-mcp/vue-agenda-inconnue ()
  "Objectif : vue non exposée (TMP).
Attendu   : erreur d'outil.
Pourquoi  : seules les vues ea, ep, et, ec, ew, ed sont publiées."
  (with-mcp-gtd
    (should-error (gtd-pilotage-mcp-vue-agenda "TMP") :type 'mcp-server-lib-tool-error)))

(ert-deftest gtd-pilotage-mcp/enregistrement ()
  "Objectif : serveur gtd-pilotage.
Attendu   : 4 outils en lecture seule.
Pourquoi  : serveur de lecture."
  (gtd-pilotage-mcp-enable)
  (unwind-protect
      (let ((outils (test-mcp-outils "gtd-pilotage")))
        (should (equal (mapcar #'car outils)
                       '("lister_projets" "actions_par_acteur" "chercher_tag" "vue_agenda")))
        (should (cl-every (lambda (o) (plist-get (cdr o) :read-only)) outils)))
    (gtd-pilotage-mcp-disable)))
