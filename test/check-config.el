;;; test/check-config.el --- Tests statiques de la config Doom -*- lexical-binding: t; -*-
;; Usage : emacs --batch -Q -l test/check-config.el   (depuis la racine du dépôt)
;; Vérifie, sans installer Doom :
;;  1. que chaque fichier .el se lit sans erreur de syntaxe (parenthèses, chaînes) ;
;;  2. que chaque (load! "…") de config.el pointe vers un fichier existant.
(require 'cl-lib)
(defvar check-root (file-name-directory (directory-file-name
                     (file-name-directory (or load-file-name buffer-file-name)))))
(defvar check-errors 0)
(defun check-fail (fmt &rest args)
  (setq check-errors (1+ check-errors))
  (princ (concat "ÉCHEC  " (apply #'format fmt args) "\n")))
(defun check-ok (fmt &rest args) (princ (concat "OK     " (apply #'format fmt args) "\n")))

;; 1. Syntaxe
(dolist (f (directory-files-recursively check-root "\\.el\\'"))
  (unless (string-match-p "/\\.git/" f)
    (with-temp-buffer
      (insert-file-contents f)
      (emacs-lisp-mode)
      (condition-case err
          (progn (goto-char (point-min))
                 (while (progn (forward-comment (buffer-size)) (not (eobp)))
                   (read (current-buffer)))
                 (check-ok "syntaxe  %s" (file-relative-name f check-root)))
        (error (check-fail "syntaxe  %s : %S" (file-relative-name f check-root) err))))))

;; 2. Cibles de load!
(with-temp-buffer
  (insert-file-contents (expand-file-name "config.el" check-root))
  (goto-char (point-min))
  (while (re-search-forward "^[ \t]*(load! \"\\([^\"]+\\)\"" nil t)
    (let* ((name (match-string 1))
           (path (expand-file-name (concat name ".el") check-root)))
      (if (file-exists-p path)
          (check-ok "load!    %s.el" name)
        (check-fail "load!    %s.el introuvable" name)))))

(princ (format "\n%d échec(s)\n" check-errors))
(kill-emacs (if (zerop check-errors) 0 1))
