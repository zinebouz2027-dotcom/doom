;;; mcp-server-lib.el --- Bouchon de test -*- lexical-binding: t; -*-
;; Reproduit la petite partie de l'API de mcp-server-lib.el utilisée par
;; lisp/mcp/ : enregistrement des serveurs (mémorisé pour les assertions),
;; erreurs d'outil et macro de gestion d'erreurs.

(defvar mcp-stub-serveurs (make-hash-table :test #'equal)
  "id du serveur → plist passée à `mcp-server-lib-register-server'.")

(defvar mcp-server-lib-install-directory user-emacs-directory)

(define-error 'mcp-server-lib-tool-error "MCP tool error" 'user-error)
(define-error 'mcp-server-lib-resource-error "MCP resource error")

(defun mcp-server-lib-register-server (&rest properties)
  (puthash (or (plist-get properties :id) "default") properties mcp-stub-serveurs)
  t)

(defun mcp-server-lib-unregister-server (server-id)
  (remhash server-id mcp-stub-serveurs))

(defun mcp-server-lib-server-registered-p (server-id)
  (and (gethash server-id mcp-stub-serveurs) t))

(defun mcp-server-lib-tool-throw (error-message)
  (signal 'mcp-server-lib-tool-error (list error-message)))

(defmacro mcp-server-lib-with-error-handling (&rest body)
  `(condition-case err
       (progn ,@body)
     (mcp-server-lib-tool-error (signal (car err) (cdr err)))
     (error (mcp-server-lib-tool-throw (error-message-string err)))))

(provide 'mcp-server-lib)
