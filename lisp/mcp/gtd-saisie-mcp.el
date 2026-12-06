;;; gtd-saisie-mcp.el --- Serveur MCP « gtd-saisie » (ÉCRITURE) -*- lexical-binding: t; -*-

;; Contextes bornés : Capture (lisp/capture/my-capture.el) et
;; Ingestion InboxMail (lisp/ingestion/inbox-mail.el).
;; C'est le SEUL serveur qui modifie des fichiers : l'activer à la demande.
;; Chaque écriture est sauvegardée, ce qui déclenche un commit git
;; (my-autocommit) : trace et retour arrière gratuits. L'AuditFormel, lui,
;; se lance à la demande (M-x gtd-audit-buffer, ou l'outil audit_fichier).
;; Activation par le client MCP :
;;   emacs-mcp-stdio.sh --server-id=gtd-saisie \
;;     --init-function=gtd-saisie-mcp-enable --stop-function=gtd-saisie-mcp-disable

(require 'mcp-gtd-commun)

(defconst gtd-saisie-mcp-id "gtd-saisie")

(defconst gtd-saisie-mcp-modeles '("t" "n")
  "Modèles de capture autorisés : collecte dans l'Inbox (HeadingTodo, HeadingNext).
Les modèles du Journal (points, revues) restent manuels : ils pointent le temps.")

(defun gtd-saisie-mcp--cible (modele)
  "(FICHIER TITRE TODOKEYWORD) du modèle de capture MODELE (lu dans my-capture.el)."
  (unless (member modele gtd-saisie-mcp-modeles)
    (mcp-gtd-commun-erreur "Modèle non autorisé : %s (attendu : %s)" modele
                           (string-join gtd-saisie-mcp-modeles ", ")))
  (pcase (assoc modele org-capture-templates)
    (`(,_ ,_ entry (file+headline ,fichier ,titre) ,gabarit . ,_)
     (list (expand-file-name (if (symbolp fichier) (symbol-value fichier) fichier))
           titre
           (and (string-match "\\`\\* \\([A-Z]+\\) " gabarit) (match-string 1 gabarit))))
    (_ (mcp-gtd-commun-erreur "Modèle %s introuvable dans org-capture-templates" modele))))

(defun gtd-saisie-mcp--texte (texte)
  "TEXTE nettoyé pour un titre Org (une ligne, sans étoiles de tête)."
  (let ((s (string-trim (replace-regexp-in-string "[\n\r]+" " " (or texte "")))))
    (setq s (string-trim (replace-regexp-in-string "\\`\\*+" "" s)))
    (when (string-empty-p s) (mcp-gtd-commun-erreur "Texte vide"))
    s))

(defun gtd-saisie-mcp-capturer (modele texte)
  "Collecte un élément dans l'Inbox, comme le modèle de capture MODELE.

MCP Parameters:
  modele - t (HeadingTodo, à clarifier) ou n (HeadingNext, action déjà claire)
  texte - titre de l'élément, en une ligne"
  (mcp-gtd-commun-protege
    (pcase-let* ((`(,fichier ,titre ,mot-cle) (gtd-saisie-mcp--cible modele))
                 (texte (gtd-saisie-mcp--texte texte))
                 (fichier (mcp-gtd-commun-fichier (mcp-gtd-commun-relatif fichier))))
      (mcp-gtd-commun-avec-fichier fichier
        (let ((pos (org-find-exact-headline-in-buffer titre)))
          (unless pos (mcp-gtd-commun-erreur "Titre « %s » absent de %s" titre
                                             (mcp-gtd-commun-relatif fichier)))
          (goto-char pos)
          (let ((niveau (1+ (org-outline-level))))
            (org-end-of-subtree t t)
            (unless (bolp) (insert "\n"))
            (insert (make-string niveau ?*) " " mot-cle " " texte "\n"
                    (format-time-string "[%Y-%m-%d %a %H:%M]") " capturé via MCP\n"))
          (save-buffer)))
      (format "%s « %s » ajouté sous %s dans %s" mot-cle texte titre
              (mcp-gtd-commun-relatif fichier)))))

(defun gtd-saisie-mcp-trier-inbox-mail ()
  "Trie le FichierInboxMail (fab/trie-inbox-mail) et renvoie sa section Output."
  (mcp-gtd-commun-protege
    (let ((fichier (mcp-gtd-commun-fichier
                    (mcp-gtd-commun-relatif (expand-file-name org-default-notes-file)))))
      (mcp-gtd-commun-avec-fichier fichier
        (fab/trie-inbox-mail)
        (save-buffer)
        (goto-char (point-min))
        (if (re-search-forward "^\\* Output" nil t)
            (buffer-substring-no-properties (line-beginning-position) (point-max))
          "Tri terminé (pas de section Output).")))))

(defun gtd-saisie-mcp-enable ()
  "Active le serveur MCP gtd-saisie (écriture)."
  (mcp-gtd-commun-enregistrer
   gtd-saisie-mcp-id
   :instructions "Saisie GTD (ÉCRITURE). capturer : collecte dans l'Inbox ; t = HeadingTodo (à clarifier, sans date), n = HeadingNext. trier_inbox_mail : transforme les mails exportés en HeadingNext ou HeadingDelegated selon allTag.csv. Demander confirmation à l'utilisateur avant chaque écriture."
   :tools
   (list (list #'gtd-saisie-mcp-capturer :id "capturer"
               :title "Capturer dans l'Inbox"
               :description "Ajoute un HeadingTodo ou un HeadingNext dans l'Inbox (modifie un fichier)")
         (list #'gtd-saisie-mcp-trier-inbox-mail :id "trier_inbox_mail"
               :title "Trier l'InboxMail"
               :description "Trie le FichierInboxMail et renvoie le compte rendu (modifie un fichier)"))))

(defun gtd-saisie-mcp-disable ()
  "Désactive le serveur MCP gtd-saisie."
  (mcp-gtd-commun-desenregistrer gtd-saisie-mcp-id))

(provide 'gtd-saisie-mcp)
;;; gtd-saisie-mcp.el ends here
