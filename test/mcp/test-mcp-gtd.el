;;; test-mcp-gtd.el --- Catalogue des serveurs MCP -*- lexical-binding: t; -*-
(require 'test-helper)

(ert-deftest mcp-gtd/catalogue-complet ()
  "Objectif : catalogue des serveurs.
Attendu   : 5 serveurs dans l'ordre, chacun avec ses fonctions d'activation et d'arrêt et son mode.
Pourquoi  : point d'entrée unique de la couche MCP."
  (should (equal (mapcar #'car mcp-gtd-serveurs)
                 '("gtd-audit" "gtd-pilotage" "gtd-revue" "gtd-tags" "gtd-saisie")))
  (dolist (s mcp-gtd-serveurs)
    (should (fboundp (nth 1 s)))
    (should (fboundp (nth 2 s)))
    (should (memq (nth 3 s) '(lecture ecriture)))))

(ert-deftest mcp-gtd/un-seul-serveur-d-ecriture ()
  "Objectif : serveurs d'écriture.
Attendu   : seulement gtd-saisie.
Pourquoi  : un seul interrupteur pour tout ce qui modifie les fichiers."
  (should (equal '("gtd-saisie")
                 (mapcar #'car (cl-remove-if-not (lambda (s) (eq (nth 3 s) 'ecriture))
                                                 mcp-gtd-serveurs)))))

(ert-deftest mcp-gtd/commande-claude ()
  "Objectif : commande « claude mcp add » d'un serveur.
Attendu   : chemin du script échappé (espaces), --server-id, --init-function et --stop-function corrects ; serveur inconnu refusé.
Pourquoi  : commande prête à copier dans un terminal."
  (let ((mcp-server-lib-install-directory "/opt/emacs d/"))
    (should (equal (mcp-gtd-commande-claude "gtd-tags")
                   (concat "claude mcp add -s user -t stdio gtd-tags -- "
                           (shell-quote-argument "/opt/emacs d/emacs-mcp-stdio.sh")
                           " --server-id=gtd-tags --init-function=gtd-tags-mcp-enable"
                           " --stop-function=gtd-tags-mcp-disable")))
    (should-error (mcp-gtd-commande-claude "inconnu") :type 'user-error)))

(ert-deftest mcp-gtd/commandes-sans-puis-avec-ecriture ()
  "Objectif : commandes de tous les serveurs.
Attendu   : 4 commandes sans gtd-saisie ; avec C-u, gtd-saisie est inclus.
Pourquoi  : l'écriture n'est déclarée que sur demande explicite."
  (let ((lecture (mcp-gtd-commandes-claude))
        (tout (mcp-gtd-commandes-claude t)))
    (should (= 4 (cl-count-if (lambda (l) (string-prefix-p "claude mcp add" l))
                              (split-string lecture "\n"))))
    (should-not (string-match-p "gtd-saisie" lecture))
    (should (string-match-p "--server-id=gtd-saisie" tout))))

(ert-deftest mcp-gtd/activer-et-desactiver-tous ()
  "Objectif : activation groupée.
Attendu   : les 4 serveurs de lecture sont enregistrés, pas gtd-saisie ; avec C-u, gtd-saisie aussi ; tout est retiré ensuite.
Pourquoi  : test rapide depuis Emacs."
  (mcp-gtd-activer-tous)
  (unwind-protect
      (progn
        (dolist (id '("gtd-audit" "gtd-pilotage" "gtd-revue" "gtd-tags"))
          (should (mcp-server-lib-server-registered-p id)))
        (should-not (mcp-server-lib-server-registered-p "gtd-saisie"))
        (should (string-match-p "gtd-tags +lecture +enregistré" (mcp-gtd-etat)))
        (mcp-gtd-activer-tous t)
        (should (mcp-server-lib-server-registered-p "gtd-saisie")))
    (mcp-gtd-desactiver-tous))
  (dolist (s mcp-gtd-serveurs)
    (should-not (mcp-server-lib-server-registered-p (car s)))))
