;;; my-editing.el --- Comportement de l'édition -*- lexical-binding: t; -*-

;;; Commentary:
;; Préférences générales d'édition, indépendantes d'Org.

;;; Code:

;;;; Complétion

(setq completion-ignore-case t)

;; Avec vertico, Doom impose le style orderless (après config.el) : un
;; `(setq completion-styles '(flex))' serait écrasé. On garde orderless
;; (recherche exacte, plusieurs mots séparés par des espaces : « mes pro »)
;; et on ajoute la recherche approximative À LA DEMANDE avec le préfixe ~ :
;;   ~mepr  → MesProjets
(defun my/orderless-flex-tilde (motif _index _total)
  "Morceau MOTIF commençant par ~ : recherche approximative (orderless-flex).
Un ~ seul reste un caractère ordinaire."
  (when (and (string-prefix-p "~" motif) (> (length motif) 1))
    `(orderless-flex . ,(substring motif 1))))

(after! orderless
  (add-to-list 'orderless-style-dispatchers #'my/orderless-flex-tilde))

;;;; Sécurité / fichiers

;; Accepte toutes les variables locales des fichiers sans demander.
(setq enable-local-variables :all)

;; turn auto-save back on...
(setq auto-save-default t)

;; Recharge automatiquement les fichiers modifiés sur le disque par un
;; programme externe.
(global-auto-revert-mode 1)
(auto-revert-mode)

;;;; Shell

;; disable company mode in shell
(add-hook 'shell-mode-hook (lambda ()
                             (company-mode -1)))

;;;; Recherche

(setq ag-highlight-search t)

;;;; Michael's Preferences                  *** -------------------------------
(setq kill-whole-line t)                   ;;; Killing line also deletes \n
(setq next-line-add-newlines nil)          ;;; Down arrow won't add \n at end
(setq-default require-final-newline t)           ;;; Put \n at end of last line
(setq make-backup-files t)                 ;;; Make backup files (t = oui !)
(setq line-number-mode t)                  ;;; Put line number in display
(setq default-major-mode 'text-mode)       ;;; New buffers are text mode
;;(setq fill-column 80)                      ;;; Text lines limit to 80 chars
;;(add-hook 'text-mode-hook 'turn-on-auto-fill) ;;; Line limit on in text mode
                                           ;;; -------------------------------

;;;; Syntaxe

;; L'apostrophe est une ponctuation (et non un constituant de mot) en
;; Emacs Lisp et en mode texte.
(modify-syntax-entry ?' "." emacs-lisp-mode-syntax-table)
(modify-syntax-entry ?' "." text-mode-syntax-table)

;;; my-editing.el ends here
