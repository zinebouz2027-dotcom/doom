;;; test-mcp-gtd-commun.el --- Couche MCP : garde-fous communs -*- lexical-binding: t; -*-
(require 'test-helper)

(ert-deftest mcp-commun/fichier-dans-le-perimetre ()
  "Objectif : accès à un fichier GTD.
Attendu   : un chemin relatif est résolu sous org-directory et réaffiché en relatif.
Pourquoi  : le client désigne les fichiers par rapport à RoamNotes."
  (with-mcp-gtd
    (should (equal (mcp-gtd-commun-fichier "MesProjets.txt")
                   (expand-file-name "MesProjets.txt" org-directory)))
    (should (equal (mcp-gtd-commun-relatif (mcp-gtd-commun-fichier "Tmp/AClasser.txt"))
                   "Tmp/AClasser.txt"))))

(ert-deftest mcp-commun/fichier-hors-perimetre-refuse ()
  "Objectif : accès hors du périmètre.
Attendu   : ../../etc/passwd, /etc/hosts, un fichier absent et un chemin vide sont refusés (erreur d'outil).
Pourquoi  : l'IA ne doit lire que les fichiers GTD."
  (with-mcp-gtd
    (should-error (mcp-gtd-commun-fichier "../../etc/passwd") :type 'mcp-server-lib-tool-error)
    (should-error (mcp-gtd-commun-fichier "/etc/hosts") :type 'mcp-server-lib-tool-error)
    (should-error (mcp-gtd-commun-fichier "absent.txt") :type 'mcp-server-lib-tool-error)
    (should-error (mcp-gtd-commun-fichier "  ") :type 'mcp-server-lib-tool-error)))

(ert-deftest mcp-commun/fichiers-gtd-limites-a-org-directory ()
  "Objectif : liste des fichiers GTD.
Attendu   : /etc/hosts ajouté à l'agenda est écarté ; 2 fichiers restent.
Pourquoi  : même l'agenda ne fait pas sortir du périmètre."
  (with-mcp-gtd
    (let ((org-agenda-files (cons "/etc/hosts" org-agenda-files)))
      (should (= 2 (length (mcp-gtd-commun-fichiers-gtd))))
      (should-not (member "/etc/hosts" (mcp-gtd-commun-fichiers-gtd))))))

(ert-deftest mcp-commun/exclusion-toreview ()
  "Objectif : détection de l'ExclusionToReview.
Attendu   : les titres sous un TOREVIEW (à tout niveau) sont exclus ; le TOREVIEW lui-même et un titre voisin ne le sont pas.
Pourquoi  : le contenu des notes de réunion ne sort jamais par MCP."
  (with-org-buffer (format-time-string "* TOREVIEW [%Y-%m-%d]R\n** NEXT Dessous\n*** NEXT Plus bas\n* NEXT Ailleurs\n")
    (test-goto-heading "Dessous") (should (mcp-gtd-commun-sous-toreview-p))
    (test-goto-heading "Plus bas") (should (mcp-gtd-commun-sous-toreview-p))
    (test-goto-heading "TOREVIEW") (should-not (mcp-gtd-commun-sous-toreview-p))
    (test-goto-heading "Ailleurs") (should-not (mcp-gtd-commun-sous-toreview-p))))

(ert-deftest mcp-commun/buffer-referme-seulement-s-il-etait-ferme ()
  "Objectif : buffers ouverts par un outil.
Attendu   : un fichier fermé est refermé après lecture ; un fichier déjà ouvert le reste.
Pourquoi  : l'IA ne doit pas encombrer ni fermer les buffers de l'utilisatrice."
  (with-mcp-gtd
    (let ((f (mcp-gtd-commun-fichier "MesProjets.txt")))
      (should-not (find-buffer-visiting f))
      (should (eq 'org-mode (mcp-gtd-commun-avec-fichier f major-mode)))
      (should-not (find-buffer-visiting f))
      (let ((b (find-file-noselect f)))
        (unwind-protect
            (progn (mcp-gtd-commun-avec-fichier f t)
                   (should (buffer-live-p b)))
          (kill-buffer b))))))

(ert-deftest mcp-commun/erreurs-converties-en-erreur-d-outil ()
  "Objectif : gestion des erreurs.
Attendu   : toute erreur devient une erreur d'outil MCP ; une valeur normale passe.
Pourquoi  : le client reçoit un message clair au lieu d'un plantage."
  (should-error (mcp-gtd-commun-protege (error "boum")) :type 'mcp-server-lib-tool-error)
  (should-error (mcp-gtd-commun-protege (mcp-gtd-commun-erreur "x %d" 1))
                :type 'mcp-server-lib-tool-error)
  (should (equal "ok" (mcp-gtd-commun-protege "ok"))))

(ert-deftest mcp-commun/lignes ()
  "Objectif : mise en forme des réponses.
Attendu   : lignes jointes par des retours à la ligne ; message par défaut si la liste est vide.
Pourquoi  : une réponse vide doit le dire."
  (should (equal "a\nb" (mcp-gtd-commun-lignes '("a" "b"))))
  (should (equal "rien" (mcp-gtd-commun-lignes nil "rien"))))

(ert-deftest mcp-commun/enregistrement ()
  "Objectif : enregistrement d'un serveur.
Attendu   : le serveur est enregistré avec son nom, puis retiré.
Pourquoi  : mécanisme commun aux 5 serveurs."
  (mcp-gtd-commun-enregistrer "test-srv" :tools nil)
  (should (mcp-server-lib-server-registered-p "test-srv"))
  (should (equal "test-srv" (plist-get (gethash "test-srv" mcp-stub-serveurs) :name)))
  (mcp-gtd-commun-desenregistrer "test-srv")
  (should-not (mcp-server-lib-server-registered-p "test-srv")))
