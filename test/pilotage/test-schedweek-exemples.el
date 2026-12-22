;;; test-schedweek-exemples.el --- SCHEDWEEK : exemples ok / ko -*- lexical-binding: t; -*-
;;
;; Les cas sont dans test/pilotage/exemples/schedweek/, lisibles sans Lisp :
;;   schedweek-<NN>-ok.org   bien écrit : aucune violation, et résultat après DONE
;;   schedweek-<NN>-ko.org   mal écrit  : exactement une violation, celle d'ATTENDU
(require 'test-helper)
(unless (featurep 'my-schedweek) (test-load-module "pilotage/my-schedweek"))

(defconst test-schedweek-dir (expand-file-name "test/pilotage/exemples/schedweek/" test-root))

(defun test-schedweek-fichiers (suffixe)
  (directory-files test-schedweek-dir t (format "\\`schedweek-[0-9]+-%s\\.org\\'" suffixe)))

(defmacro with-exemple-schedweek (fichier &rest corps)
  "CORPS dans un buffer Org contenant FICHIER."
  (declare (indent 1))
  `(with-temp-buffer
     (insert (test-exemple-lire ,fichier))
     (let ((org-log-repeat nil) (org-log-done nil) (org-inhibit-startup t))
       (org-mode)
       (ert-info ((file-name-nondirectory ,fichier)) ,@corps))))

(ert-deftest schedweek-exemples/en-tetes-complets ()
  "Objectif : chaque exemple explique son cas, et chaque numéro a un -ok et un -ko.
Attendu   : OBJECTIF, ATTENDU et POURQUOI remplis ; APRES-DONE aussi pour un -ok.
Pourquoi  : un humain doit pouvoir vérifier le cas sans lire de Lisp."
  (let ((ok (test-schedweek-fichiers "ok")) (ko (test-schedweek-fichiers "ko")))
    (should (>= (length ok) 5))
    (should (= (length ok) (length ko)))
    (dolist (f (append ok ko))
      (ert-info ((file-name-nondirectory f))
        (dolist (cle '("OBJECTIF" "ATTENDU" "POURQUOI"))
          (should (test-exemple-entete f cle)))))
    (dolist (f ok) (should (test-exemple-entete f "APRES-DONE")))))

(ert-deftest schedweek-exemples/ok ()
  "Objectif : chaque -ok est accepté par l'audit et se répète sans week-end.
Attendu   : aucune violation ; après DONE, la ligne d'APRES-DONE sous le même titre, toujours HABIT.
Pourquoi  : c'est ce que l'utilisateur voit dans son fichier."
  (dolist (f (test-schedweek-fichiers "ok"))
    (with-exemple-schedweek f
      (should (equal "aucune violation" (test-exemple-entete f "ATTENDU")))
      (should-not (gtd-audit-buffer))
      (goto-char (point-min)) (re-search-forward "^\\* ")
      (org-todo "DONE")
      (org-back-to-heading t)
      (should (looking-at "\\* HABIT Relire les alertes\n"))
      (forward-line)
      (should (equal (test-exemple-entete f "APRES-DONE")
                     (buffer-substring-no-properties (point) (line-end-position)))))))

(ert-deftest schedweek-exemples/ko ()
  "Objectif : chaque -ko est signalé par l'audit.
Attendu   : exactement une violation, celle d'ATTENDU.
Pourquoi  : une ligne mal écrite ne doit pas passer inaperçue."
  (dolist (f (test-schedweek-fichiers "ko"))
    (with-exemple-schedweek f
      (should (equal (list (test-exemple-entete f "ATTENDU"))
                     (mapcar #'cadr (gtd-audit-buffer)))))))
