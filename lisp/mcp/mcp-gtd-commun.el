;;; mcp-gtd-commun.el --- Garde-fous communs de la couche MCP -*- lexical-binding: t; -*-

;; Couche MCP du Domain GTD (Open Host Service) — partie commune.
;; Chaque serveur (gtd-audit, gtd-pilotage, gtd-revue, gtd-saisie) expose les
;; services de domaine d'un contexte borné. Ce fichier contient ce qu'ils
;; partagent, écrit une seule fois :
;;  - périmètre : seuls les fichiers sous `org-directory' sont accessibles ;
;;  - ExclusionToReview : le SubtreeContent d'un HeadingToReview ne sort jamais ;
;;  - gestion des erreurs et des buffers ouverts pour l'occasion ;
;;  - enregistrement / désenregistrement d'un serveur auprès de mcp-server-lib.
;;
;; Aucune règle métier ici : les serveurs APPELLENT le code des contextes
;; (gtd-audit, my-agenda, my-capture, inbox-mail), ils ne le recopient pas.

(require 'cl-lib)
(require 'subr-x)
(require 'org)
;; Facultatif au chargement : la config reste utilisable avant `doom sync'.
(require 'mcp-server-lib nil t)

(defun mcp-gtd-commun-disponible-p ()
  "Non nil si mcp-server-lib est chargée."
  (featurep 'mcp-server-lib))

(defun mcp-gtd-commun-erreur (fmt &rest args)
  "Signale une erreur d'outil MCP (message FMT et ARGS) lisible par le client."
  (let ((msg (apply #'format fmt args)))
    (if (fboundp 'mcp-server-lib-tool-throw)
        (mcp-server-lib-tool-throw msg)
      (user-error "%s" msg))))

(defmacro mcp-gtd-commun-protege (&rest body)
  "Exécute BODY ; toute erreur devient une erreur d'outil MCP."
  (declare (indent 0))
  `(condition-case err
       (progn ,@body)
     (error
      (if (and (get (car err) 'error-conditions)
               (memq 'mcp-server-lib-tool-error (get (car err) 'error-conditions)))
          (signal (car err) (cdr err))
        (mcp-gtd-commun-erreur "%s" (error-message-string err))))))

;;; Périmètre

(defun mcp-gtd-commun-fichier (chemin)
  "Chemin absolu de CHEMIN (relatif à `org-directory'), contrôlé.
Refuse tout fichier hors de `org-directory' ou inexistant."
  (when (or (null chemin) (string-empty-p (string-trim chemin)))
    (mcp-gtd-commun-erreur "Chemin vide"))
  (let ((fichier (expand-file-name chemin org-directory)))
    (unless (file-in-directory-p fichier org-directory)
      (mcp-gtd-commun-erreur "Hors de org-directory : %s" chemin))
    (unless (file-regular-p fichier)
      (mcp-gtd-commun-erreur "Fichier introuvable : %s" chemin))
    fichier))

(defun mcp-gtd-commun-relatif (fichier)
  "FICHIER relatif à `org-directory' (pour les réponses)."
  (file-relative-name fichier org-directory))

(defun mcp-gtd-commun-fichiers-gtd ()
  "Fichiers GTD : `org-agenda-files' situés sous `org-directory'."
  (cl-remove-if-not (lambda (f) (and (file-regular-p f)
                                     (file-in-directory-p f org-directory)))
                    (org-agenda-files t)))

(defmacro mcp-gtd-commun-avec-fichier (fichier &rest body)
  "Exécute BODY dans le buffer Org de FICHIER.
Si le buffer n'était pas ouvert avant, il est refermé après."
  (declare (indent 1))
  (let ((existant (make-symbol "existant")) (buf (make-symbol "buf")))
    `(let* ((,existant (find-buffer-visiting ,fichier))
            (,buf (or ,existant (find-file-noselect ,fichier))))
       (unwind-protect
           (with-current-buffer ,buf
             (unless (derived-mode-p 'org-mode) (org-mode))
             (org-with-wide-buffer ,@body))
         (unless (or ,existant (buffer-modified-p ,buf))
           (kill-buffer ,buf))))))

;;; ExclusionToReview

(defun mcp-gtd-commun-sous-toreview-p ()
  "Non nil si le Heading au point est dans le SubtreeContent d'un TOREVIEW.
Le HeadingToReview lui-même n'est pas exclu."
  (save-excursion
    (org-back-to-heading t)
    (let (exclu)
      (while (and (not exclu) (org-up-heading-safe))
        (when (equal (org-get-todo-state) "TOREVIEW") (setq exclu t)))
      exclu)))

;;; Format des réponses

(defun mcp-gtd-commun-lignes (lignes &optional vide)
  "Joint LIGNES par des retours à la ligne ; VIDE si la liste est vide."
  (if lignes (string-join lignes "\n") (or vide "(aucun résultat)")))

(defun mcp-gtd-commun-planification ()
  "Chaîne \"SCHEDULED|DEADLINE\" de l'Entry au point (vide si absente)."
  (format "%s|%s" (or (org-entry-get nil "SCHEDULED") "")
          (or (org-entry-get nil "DEADLINE") "")))

;;; Enregistrement

(defun mcp-gtd-commun-enregistrer (id &rest proprietes)
  "Enregistre le serveur MCP ID avec PROPRIETES (voir `mcp-server-lib-register-server')."
  (unless (mcp-gtd-commun-disponible-p)
    (user-error "mcp-server-lib n'est pas installée (packages.el puis doom sync)"))
  (apply #'mcp-server-lib-register-server :id id :name id proprietes))

(defun mcp-gtd-commun-desenregistrer (id)
  "Retire le serveur MCP ID."
  (when (mcp-gtd-commun-disponible-p)
    (mcp-server-lib-unregister-server id)))

(provide 'mcp-gtd-commun)
;;; mcp-gtd-commun.el ends here
