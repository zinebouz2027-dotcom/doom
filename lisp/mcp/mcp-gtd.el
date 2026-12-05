;;; mcp-gtd.el --- Catalogue des serveurs MCP du Domain GTD -*- lexical-binding: t; -*-

;; Point d'entrée de la couche MCP : la liste de TOUS les serveurs, et les
;; commandes pour les déclarer auprès d'un client (Claude Code) ou les
;; activer d'un coup (diagnostic depuis Emacs).
;;
;;   M-x mcp-gtd-commandes-claude   → buffer avec les « claude mcp add » à copier
;;   M-x mcp-gtd-etat               → serveurs enregistrés ou non
;;   (mcp-gtd-activer-tous)         → enregistre tous les serveurs de lecture

(require 'mcp-gtd-commun)
(require 'gtd-audit-mcp)
(require 'gtd-pilotage-mcp)
(require 'gtd-revue-mcp)
(require 'gtd-tags-mcp)
(require 'gtd-saisie-mcp)

(defconst mcp-gtd-serveurs
  '(("gtd-audit"    gtd-audit-mcp-enable    gtd-audit-mcp-disable    lecture
     "AuditFormel : violations des RULE-…")
    ("gtd-pilotage" gtd-pilotage-mcp-enable gtd-pilotage-mcp-disable lecture
     "Pilotage : projets, BilanProjet, actions par TagActeur, vues d'agenda, ListeTag")
    ("gtd-revue"    gtd-revue-mcp-enable    gtd-revue-mcp-disable    lecture
     "AuditIA : référentiels et WeeklyReview précédente")
    ("gtd-tags"     gtd-tags-mcp-enable     gtd-tags-mcp-disable     lecture
     "Tags dans MesProjets perso et pro")
    ("gtd-saisie"   gtd-saisie-mcp-enable   gtd-saisie-mcp-disable   ecriture
     "Capture dans l'Inbox, tri de l'InboxMail"))
  "Serveurs MCP : (ID ENABLE DISABLE LECTURE-OU-ECRITURE DESCRIPTION).")

(defun mcp-gtd--script ()
  "Chemin de emacs-mcp-stdio.sh (installé par `mcp-server-lib-install')."
  (expand-file-name "emacs-mcp-stdio.sh"
                    (or (bound-and-true-p mcp-server-lib-install-directory)
                        user-emacs-directory)))

(defun mcp-gtd-commande-claude (id)
  "Commande « claude mcp add » pour le serveur ID."
  (pcase (assoc id mcp-gtd-serveurs)
    (`(,id ,enable ,disable . ,_)
     (format "claude mcp add -s user -t stdio %s -- %s --server-id=%s --init-function=%s --stop-function=%s"
             id (shell-quote-argument (mcp-gtd--script)) id enable disable))
    (_ (user-error "Serveur MCP inconnu : %s" id))))

(defun mcp-gtd-commandes-claude (&optional avec-ecriture)
  "Commandes de déclaration de tous les serveurs auprès de Claude Code.
Le serveur d'écriture n'est inclus que si AVEC-ECRITURE (préfixe C-u)."
  (interactive "P")
  (let ((texte
         (mapconcat
          (pcase-lambda (`(,id ,_ ,_ ,mode ,desc))
            (format "# %s (%s)\n%s" desc mode (mcp-gtd-commande-claude id)))
          (cl-remove-if (lambda (s) (and (eq (nth 3 s) 'ecriture) (not avec-ecriture)))
                        mcp-gtd-serveurs)
          "\n\n")))
    (when (called-interactively-p 'interactive)
      (with-current-buffer (get-buffer-create "*mcp-gtd*")
        (erase-buffer)
        (insert "# À copier dans un terminal (M-x mcp-server-lib-start dans Emacs avant usage)\n\n"
                texte "\n")
        (sh-mode)
        (pop-to-buffer (current-buffer))))
    texte))

(defun mcp-gtd-activer-tous (&optional avec-ecriture)
  "Enregistre tous les serveurs de lecture (et celui d'écriture si AVEC-ECRITURE)."
  (interactive "P")
  (dolist (s mcp-gtd-serveurs)
    (unless (and (eq (nth 3 s) 'ecriture) (not avec-ecriture))
      (funcall (nth 1 s)))))

(defun mcp-gtd-desactiver-tous ()
  "Retire tous les serveurs MCP GTD."
  (interactive)
  (dolist (s mcp-gtd-serveurs) (funcall (nth 2 s))))

(defun mcp-gtd-etat ()
  "État d'enregistrement de chaque serveur (affiché si appelé interactivement)."
  (interactive)
  (let ((texte (mapconcat
                (lambda (s)
                  (format "%-13s %-9s %s" (car s) (nth 3 s)
                          (if (and (fboundp 'mcp-server-lib-server-registered-p)
                                   (mcp-server-lib-server-registered-p (car s)))
                              "enregistré" "—")))
                mcp-gtd-serveurs "\n")))
    (when (called-interactively-p 'interactive) (message "%s" texte))
    texte))

(provide 'mcp-gtd)
;;; mcp-gtd.el ends here
