;;; test-my-capture.el -*- lexical-binding: t; -*-
(require 'test-helper)

(defun test-capture-modeles ()
  "Modèles complets (hors entrées de groupe)."
  (cl-remove-if (lambda (m) (= 2 (length m))) org-capture-templates))

(ert-deftest my-capture/touches-uniques ()
  (let ((keys (mapcar #'car org-capture-templates)))
    (should (equal keys (delete-dups (copy-sequence keys))))))

(ert-deftest my-capture/touches-attendues ()
  (dolist (k '("T" "TX" "TN" "TH" "TC" "TV" "TD" "S" "Sk" "Sd" "Sm" "Ss"
               "t" "n" "j" "p" "f" "D" "w"))
    (should (assoc k org-capture-templates))))

(ert-deftest my-capture/groupes-avant-sous-touches ()
  ;; Une touche à 2 caractères doit suivre l'entrée de groupe de son préfixe.
  (let (vus)
    (dolist (m org-capture-templates)
      (when (= 2 (length (car m)))
        (should (member (substring (car m) 0 1) vus)))
      (push (car m) vus))))

(ert-deftest my-capture/structure-des-modeles ()
  (dolist (m (test-capture-modeles))
    (should (eq (nth 2 m) 'entry))
    (should (memq (car (nth 3 m)) '(file+headline file+datetree file+olp+datetree)))
    (should (stringp (nth 4 m)))
    ;; Les options forment une plist valide.
    (should (cl-evenp (length (nthcdr 5 m))))))

(ert-deftest my-capture/pointage ()
  (dolist (k '("TX" "Sk" "Ss" "j" "p" "D" "w"))
    (let ((m (assoc k org-capture-templates)))
      (should (plist-get (nthcdr 5 m) :clock-in))
      (should (plist-get (nthcdr 5 m) :clock-keep))))
  (dolist (k '("t" "n" "f"))
    (should-not (plist-get (nthcdr 5 (assoc k org-capture-templates)) :clock-in))))

(ert-deftest my-capture/destinations ()
  (should (eq (nth 1 (nth 3 (assoc "t" org-capture-templates))) 'org-default-travail-file))
  (should (equal (nth 2 (nth 3 (assoc "t" org-capture-templates))) "Inbox"))
  (should (eq (nth 1 (nth 3 (assoc "TX" org-capture-templates))) 'org-default-point-file))
  (should (eq 'week (plist-get (nthcdr 5 (assoc "f" org-capture-templates)) :tree-type))))

(ert-deftest my-capture/tiroir-id-dans-les-modeles-personnes ()
  (dolist (k '("TX" "TN" "TH" "TC" "TV" "TD"))
    (should (string-match-p "%(org-id-uuid)" (nth 4 (assoc k org-capture-templates))))))

(ert-deftest my-capture/coller-personnes ()
  (cl-letf (((symbol-function 'gui-get-selection) (lambda (&rest _) nil)))
    (with-temp-buffer
      (let ((kill-ring (list "DUPONT, Jean; MARTIN, Paul (EXT);\n BERNARD , Léa ;")))
        (fpe-paste-personnes)
        (should (equal (buffer-string)
                       "[[roam:JeanDUPONT]]\n[[roam:PaulMARTIN]]\n[[roam:LéaBERNARD]]"))))))

(ert-deftest my-capture/coller-personnes-sans-virgule ()
  (cl-letf (((symbol-function 'gui-get-selection) (lambda (&rest _) "Texte libre")))
    (with-temp-buffer
      (fpe-paste-personnes)
      (should (equal (buffer-string) "Texte libre")))))

(ert-deftest my-capture/raccourci ()
  (should (eq (global-key-binding (kbd "M-p")) 'fpe-paste-personnes)))
