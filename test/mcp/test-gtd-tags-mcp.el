;;; test-gtd-tags-mcp.el --- Serveur MCP gtd-tags (perso et pro) -*- lexical-binding: t; -*-
(require 'test-helper)

(ert-deftest gtd-tags-mcp/espaces-par-defaut-depuis-my-env ()
  "Objectif : espaces calculés depuis le profil.
Attendu   : perso → …Perso/RoamNotes/, pro → …RoamNotes/ ; chemins différents.
Pourquoi  : les deux espaces viennent de my/env-profils, sans chemin fourni par le client."
  (let ((e (gtd-tags-mcp--espaces-par-defaut)))
    (should (equal (mapcar #'car e) '("perso" "pro")))
    (should (string-match-p "Perso/RoamNotes/\\'" (cdr (assoc "perso" e))))
    (should (string-match-p "RoamNotes/\\'" (cdr (assoc "pro" e))))
    (should-not (equal (cdr (assoc "perso" e)) (cdr (assoc "pro" e))))))

(ert-deftest gtd-tags-mcp/espaces-disponibles ()
  "Objectif : outil espaces.
Attendu   : perso et pro « présent » ; après suppression de MesProjets perso : « absent ».
Pourquoi  : savoir quels espaces sont lisibles."
  (with-espaces-perso-pro
    (let ((r (gtd-tags-mcp-espaces-disponibles)))
      (should (string-match-p "^perso|.*Perso/RoamNotes/MesProjets\\.txt|présent$" r))
      (should (string-match-p "^pro|.*Travail/RoamNotes/MesProjets\\.txt|présent$" r)))
    (delete-file (expand-file-name "MesProjets.txt" (cdr (assoc "perso" gtd-tags-mcp-espaces))))
    (should (string-match-p "^perso|.*|absent$" (gtd-tags-mcp-espaces-disponibles)))))

(ert-deftest gtd-tags-mcp/rechercher-dans-les-deux-espaces ()
  "Objectif : rechercher_tag @Bob dans tous les espaces.
Attendu   : « Appeler Bob » (perso) et « Tests de charge » (pro) ; pas « Secret », pas « Revue avec bob ».
Pourquoi  : recherche exacte (@Bob ≠ bob) et ExclusionToReview ; tous, vide ou TOUS = les deux espaces."
  (with-espaces-perso-pro
    (dolist (espace '("tous" "" nil "TOUS"))
      (let ((r (gtd-tags-mcp-rechercher-tag "@Bob" espace)))
        (should (string-match-p "^perso|NEXT|Appeler Bob|local|||[0-9]+$" r))
        (should (string-match-p "^pro|DELEGATED|Tests de charge|local|<[^|]+>||[0-9]+$" r))
        (should-not (string-match-p "Secret" r))
        ;; @Bob et bob (TagContributeur) sont deux tags différents
        (should-not (string-match-p "Revue avec bob" r))))))

(ert-deftest gtd-tags-mcp/rechercher-un-seul-espace ()
  "Objectif : rechercher_tag limité à un espace.
Attendu   : perso seulement pour @Bob ; « Revue avec bob » pour Bob dans pro.
Pourquoi  : on peut cibler l'espace."
  (with-espaces-perso-pro
    (let ((r (gtd-tags-mcp-rechercher-tag "@Bob" "perso")))
      (should (string-match-p "^perso|" r))
      (should-not (string-match-p "^pro|" r)))
    (should (string-match-p "^pro|NEXT|Revue avec bob|local"
                            (gtd-tags-mcp-rechercher-tag "Bob" "pro")))))

(ert-deftest gtd-tags-mcp/heritage ()
  "Objectif : tags hérités.
Attendu   : « Courir un semi » : local ; « Acheter des chaussures » : hérité.
Pourquoi  : les règles GTD tiennent compte de l'héritage."
  (with-espaces-perso-pro
    (let ((r (gtd-tags-mcp-rechercher-tag "Sport" "perso")))
      (should (string-match-p "^perso|PROJET|Courir un semi|local|" r))
      (should (string-match-p "^perso|NEXT|Acheter des chaussures|hérité|" r)))))

(ert-deftest gtd-tags-mcp/rechercher-refus-et-vide ()
  "Objectif : paramètres invalides.
Attendu   : tag vide et espace « ../etc » refusés ; tag inconnu : « Aucun Heading avec le tag @Inconnu. ».
Pourquoi  : pas d'accès arbitraire ; réponse explicite."
  (with-espaces-perso-pro
    (should-error (gtd-tags-mcp-rechercher-tag "" "tous") :type 'mcp-server-lib-tool-error)
    (should-error (gtd-tags-mcp-rechercher-tag "@Bob" "../etc") :type 'mcp-server-lib-tool-error)
    (should (equal "Aucun Heading avec le tag @Inconnu."
                   (gtd-tags-mcp-rechercher-tag "@Inconnu" "tous")))))

(ert-deftest gtd-tags-mcp/lister-tags ()
  "Objectif : outil lister_tags.
Attendu   : Sport, @P (perso), @Bob, @T (pro) déclarés ; bob NON déclaré ; « Secret » non compté.
Pourquoi  : repérer les tags utilisés mais absents de allTag.csv."
  (with-espaces-perso-pro
    (let ((r (split-string (gtd-tags-mcp-lister-tags "tous") "\n")))
      (should (member "perso|Sport|1|déclaré" r))
      (should (member "perso|@P|1|déclaré" r))
      (should (member "pro|@Bob|1|déclaré" r))   ; « Secret » sous TOREVIEW non compté
      (should (member "pro|bob|1|NON déclaré" r))
      (should (member "pro|@T|1|déclaré" r)))))

(ert-deftest gtd-tags-mcp/lister-tags-sans-csv ()
  "Objectif : espace sans allTag.csv.
Attendu   : @T est « NON déclaré ».
Pourquoi  : sans liste, rien n'est déclaré."
  (with-espaces-perso-pro
    (delete-file (expand-file-name "allTag.csv" (cdr (assoc "pro" gtd-tags-mcp-espaces))))
    (should (member "pro|@T|1|NON déclaré"
                    (split-string (gtd-tags-mcp-lister-tags "pro") "\n")))))

(ert-deftest gtd-tags-mcp/buffers-refermes ()
  "Objectif : buffers ouverts par gtd-tags.
Attendu   : aucun MesProjets ne reste ouvert après les recherches.
Pourquoi  : ne pas encombrer Emacs."
  (with-espaces-perso-pro
    (gtd-tags-mcp-rechercher-tag "@Bob" "tous")
    (gtd-tags-mcp-lister-tags "tous")
    (dolist (p gtd-tags-mcp-espaces)
      (should-not (find-buffer-visiting (expand-file-name "MesProjets.txt" (cdr p)))))))

(ert-deftest gtd-tags-mcp/enregistrement ()
  "Objectif : serveur gtd-tags.
Attendu   : 3 outils en lecture seule.
Pourquoi  : serveur de lecture."
  (gtd-tags-mcp-enable)
  (unwind-protect
      (let ((outils (test-mcp-outils "gtd-tags")))
        (should (equal (mapcar #'car outils) '("espaces" "rechercher_tag" "lister_tags")))
        (should (cl-every (lambda (o) (plist-get (cdr o) :read-only)) outils)))
    (gtd-tags-mcp-disable)))
