;;; test-my-agenda-tag.el -*- lexical-binding: t; -*-
(require 'test-helper)

(defun test-agenda-tag-blocs (tag)
  (let ((org-agenda-custom-commands nil))
    (cl-letf (((symbol-function 'org-agenda) #'ignore))
      (generate-org-agenda-command tag))
    (nth 2 (assoc "TMP" org-agenda-custom-commands))))

(ert-deftest my-agenda-tag/commande-tmp ()
  (let ((org-agenda-custom-commands '(("x" "autre" ()))))
    (cl-letf (((symbol-function 'org-agenda) #'ignore))
      (generate-org-agenda-command "@Bob"))
    (should (equal (caar org-agenda-custom-commands) "TMP"))
    (should (equal (nth 1 (car org-agenda-custom-commands)) "Tasks for Bob"))
    (should (assoc "x" org-agenda-custom-commands))))

(ert-deftest my-agenda-tag/douze-blocs ()
  (let ((b (test-agenda-tag-blocs "@Bob")))
    (should (= 12 (length b)))
    (should (equal (cadr (nth 0 b)) "@Bob+PRIORITY=\"A\""))
    (should (equal (cadr (nth 6 b)) "Bob+PRIORITY=\"A\""))
    (should (equal (cadr (nth 9 b)) "Bob-@Bob+DEADLINE<=\"<+15d>\""))))

(ert-deftest my-agenda-tag/bloc-non-planifie-avec-arobase ()
  "Le 6e bloc filtre bien le tag avec @ (régression : ancien format \"%ss\")."
  (should (equal (cadr (nth 5 (test-agenda-tag-blocs "@Bob"))) "@Bob")))

(ert-deftest my-agenda-tag/sous-journal ()
  (with-org-buffer "* Journal\n** 2026\n*** TODO Dedans\n* Autre\n** TODO Dehors\n"
    (test-goto-heading "Dedans") (should (fpe-org-under-journal-p))
    (test-goto-heading "Dehors") (should-not (fpe-org-under-journal-p))))

(ert-deftest my-agenda-tag/marquer-revu ()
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
  "Intégration : copie les nœuds du tag et marque REVU ceux sous Journal."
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
  (should (eq (global-key-binding (kbd "M-a")) 'fpe-org-agenda-tag))
  (should (eq (global-key-binding (kbd "M-A")) 'fpe-org-agenda-tag-copy)))

(ert-deftest my-agenda-tag/tmp-remplace-sans-empiler ()
  (let ((org-agenda-custom-commands '(("x" "autre" ()))))
    (cl-letf (((symbol-function 'org-agenda) #'ignore))
      (generate-org-agenda-command "@Bob")
      (generate-org-agenda-command "@Alice")
      (generate-org-agenda-command "@Bob"))
    (should (= 1 (cl-count "TMP" org-agenda-custom-commands :key #'car :test #'equal)))
    (should (equal (nth 1 (assoc "TMP" org-agenda-custom-commands)) "Tasks for Bob"))
    (should (assoc "x" org-agenda-custom-commands))))
