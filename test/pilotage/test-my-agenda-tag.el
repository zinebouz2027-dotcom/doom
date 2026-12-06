;;; test-my-agenda-tag.el -*- lexical-binding: t; -*-
(require 'test-helper)

(defun test-agenda-tag-blocs (tag)
  (let ((org-agenda-custom-commands nil))
    (cl-letf (((symbol-function 'org-agenda) #'ignore))
      (generate-org-agenda-command tag))
    (nth 2 (assoc "TMP" org-agenda-custom-commands))))

(ert-deftest my-agenda-tag/commande-tmp ()
  "Objectif : création de la vue par acteur.
Attendu   : une commande TMP « Tasks for Bob » est ajoutée en tête, les autres commandes sont conservées.
Pourquoi  : la vue est générée à la volée pour le tag choisi."
  (let ((org-agenda-custom-commands '(("x" "autre" ()))))
    (cl-letf (((symbol-function 'org-agenda) #'ignore))
      (generate-org-agenda-command "@Bob"))
    (should (equal (caar org-agenda-custom-commands) "TMP"))
    (should (equal (nth 1 (car org-agenda-custom-commands)) "Tasks for Bob"))
    (should (assoc "x" org-agenda-custom-commands))))

(ert-deftest my-agenda-tag/douze-blocs ()
  "Objectif : contenu de la vue par acteur.
Attendu   : 12 blocs ; bloc 1 : @Bob+PRIORITY=\"A\" ; bloc 7 : Bob+PRIORITY=\"A\" ; bloc 10 : Bob-@Bob+DEADLINE<=\"<+15d>\".
Pourquoi  : les 6 premiers blocs concernent le responsable (@Bob), les 6 suivants le contributeur (Bob)."
  (let ((b (test-agenda-tag-blocs "@Bob")))
    (should (= 12 (length b)))
    (should (equal (cadr (nth 0 b)) "@Bob+PRIORITY=\"A\""))
    (should (equal (cadr (nth 6 b)) "Bob+PRIORITY=\"A\""))
    (should (equal (cadr (nth 9 b)) "Bob-@Bob+DEADLINE<=\"<+15d>\""))))

(ert-deftest my-agenda-tag/bloc-non-planifie-avec-arobase ()
  "Objectif : 6e bloc de la vue par acteur.
Attendu   : filtre exactement « @Bob ».
Pourquoi  : régression : l'ancien code produisait « @Bobs »."
  (should (equal (cadr (nth 5 (test-agenda-tag-blocs "@Bob"))) "@Bob")))

(ert-deftest my-agenda-tag/sous-journal ()
  "Objectif : détection d'un titre sous « Journal ».
Attendu   : « Dedans » est sous Journal, « Dehors » non.
Pourquoi  : seuls les comptes rendus du Journal sont marqués REVU."
  (with-org-buffer "* Journal\n** 2026\n*** TODO Dedans\n* Autre\n** TODO Dehors\n"
    (test-goto-heading "Dedans") (should (fpe-org-under-journal-p))
    (test-goto-heading "Dehors") (should-not (fpe-org-under-journal-p))))

(ert-deftest my-agenda-tag/marquer-revu ()
  "Objectif : remplacement du mot-clé par REVU [date].
Attendu   : « DELEGATED Copier » devient « REVU [date du jour] Copier » ; un titre sans mot-clé est inchangé.
Pourquoi  : le compte rendu relu reste dans le Journal avec la date de relecture."
  (with-org-buffer "* Journal\n** DELEGATED Copier :@Bob:\n** Sans état\n"
    (test-goto-heading "Copier")
    (fpe-org-mark-as-reviewed)
    (should (string-match-p
             (format "^\\*\\* REVU \\[%s\\] Copier :@Bob:$" (format-time-string "%Y-%m-%d"))
             (buffer-string)))
    (test-goto-heading "Sans état")
    (fpe-org-mark-as-reviewed)
    (should (string-match-p "^\\*\\* Sans état$" (buffer-string)))))

(ert-deftest my-agenda-tag/copie-et-revue ()
  "Objectif : M-A de bout en bout.
Attendu   : les titres de @Bob sont copiés (pas celui de @Alice) ; celui du Journal devient REVU, celui des Projets reste TODO.
Pourquoi  : la revue par acteur rassemble tout et archive ce qui a été relu."
  (let* ((dir (make-temp-file "agenda-tag-" t))
         (src (test-write-file dir "src.org"
                               (concat "#+TODO: TODO NEXT | DONE REVU\n"
                                       "* Journal\n** TODO [#A] Tâche journal :@Bob:\n"
                                       "* Projets\n** TODO [#A] Tâche projet :@Bob:\n"
                                       "** TODO [#A] Autre :@Alice:\n")))
         (org-agenda-files (list src))
         (org-agenda-custom-commands nil)
         (org-agenda-finalize-hook nil)
         (org-agenda-window-setup 'current-window))
    (cl-letf (((symbol-function 'completing-read) (lambda (&rest _) "@Bob")))
      (with-temp-buffer
        (org-mode)
        (fpe-org-agenda-tag-copy)
        (let ((copie (buffer-string)))
          (should (string-match-p "Tâche journal" copie))
          (should (string-match-p "Tâche projet" copie))
          (should-not (string-match-p "Autre" copie)))))
    (with-current-buffer (find-file-noselect src)
      (revert-buffer t t)
      (should (string-match-p "^\\*\\* REVU \\[[0-9-]+\\] \\[#A\\] Tâche journal" (buffer-string)))
      (should (string-match-p "^\\*\\* TODO \\[#A\\] Tâche projet" (buffer-string)))
      (kill-buffer))))

(ert-deftest my-agenda-tag/raccourcis ()
  "Objectif : raccourcis de la revue par acteur.
Attendu   : M-a → fpe-org-agenda-tag ; M-A → fpe-org-agenda-tag-copy.
Pourquoi  : accès direct depuis n'importe quel buffer."
  (should (eq (global-key-binding (kbd "M-a")) 'fpe-org-agenda-tag))
  (should (eq (global-key-binding (kbd "M-A")) 'fpe-org-agenda-tag-copy)))

(ert-deftest my-agenda-tag/tmp-remplace-sans-empiler ()
  "Objectif : trois appels successifs à la vue par acteur.
Attendu   : une seule commande TMP, celle du dernier tag (Bob) ; les autres commandes sont conservées.
Pourquoi  : correction : l'ancien code empilait une nouvelle entrée TMP à chaque appel."
  (let ((org-agenda-custom-commands '(("x" "autre" ()))))
    (cl-letf (((symbol-function 'org-agenda) #'ignore))
      (generate-org-agenda-command "@Bob")
      (generate-org-agenda-command "@Alice")
      (generate-org-agenda-command "@Bob"))
    (should (= 1 (cl-count "TMP" org-agenda-custom-commands :key #'car :test #'equal)))
    (should (equal (nth 1 (assoc "TMP" org-agenda-custom-commands)) "Tasks for Bob"))
    (should (assoc "x" org-agenda-custom-commands))))
