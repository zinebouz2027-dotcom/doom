;;; test-my-autocommit.el -*- lexical-binding: t; -*-
(require 'test-helper)

(defun test-git-repo ()
  (let ((dir (file-name-as-directory (make-temp-file "autocommit-" t))))
    (dolist (args '(("init" "-q") ("config" "user.email" "t@t") ("config" "user.name" "Test")
                    ("config" "commit.gpgsign" "false")))
      (apply #'call-process "git" nil nil nil "-C" dir args))
    dir))

(defun test-git-count (dir)
  (with-temp-buffer
    (if (zerop (call-process "git" nil t nil "-C" dir "rev-list" "--count" "HEAD"))
        (string-to-number (buffer-string))
      0)))

(defun test-save-in (file content)
  (with-current-buffer (find-file-noselect file)
    (erase-buffer) (insert content)
    (let ((after-save-hook nil)) (save-buffer))
    (my/autocommit-after-save)
    (kill-buffer))
  (should (my/autocommit-attendre 20)))

(ert-deftest my-autocommit/hook-installe ()
  "Objectif : installation du commit automatique.
Attendu   : le chargement du module ajoute my/autocommit-after-save au hook de sauvegarde.
Pourquoi  : sans ce hook, aucune sauvegarde ne serait commitée."
  ;; Retiré par test-helper ; on vérifie que le module l'avait bien ajouté.
  (let ((after-save-hook nil))
    (load (expand-file-name "lisp/versionnement/my-autocommit" test-root) nil 'nomessage)
    (should (memq 'my/autocommit-after-save after-save-hook))))

(ert-deftest my-autocommit/racine ()
  "Objectif : dépôt git d'un fichier.
Attendu   : un fichier du dépôt donne sa racine ; hors de my/autocommit-roots ou hors dépôt : rien.
Pourquoi  : on commite le dépôt le plus proche, seulement dans les dossiers choisis."
  (let* ((repo (test-git-repo)) (f (expand-file-name "a/b.txt" repo)))
    (make-directory (file-name-directory f) t)
    (should (equal (my/autocommit--racine f) repo))
    (let ((my/autocommit-roots (list (make-temp-file "ailleurs-" t))))
      (should-not (my/autocommit--racine f)))
    (should-not (my/autocommit--racine (expand-file-name "x.txt" (make-temp-file "nogit-" t))))))

(ert-deftest my-autocommit/commit-a-la-sauvegarde ()
  "Objectif : contenu et nombre de commits.
Attendu   : 1er commit « Sauvegarde auto : 1 fichier(s) modifié(s) » avec le diff ; même contenu : pas de commit ; nouveau contenu : 2e commit.
Pourquoi  : un commit par vrai changement, avec un message qui dit quoi."
  (let* ((repo (test-git-repo)) (f (expand-file-name "note.txt" repo)))
    (test-save-in f "un\n")
    (should (= 1 (test-git-count repo)))
    (with-temp-buffer
      (call-process "git" nil t nil "-C" repo "log" "-1" "--format=%B")
      (should (string-match-p "\\`Sauvegarde auto : 1 fichier(s) modifié(s)" (buffer-string)))
      (should (string-match-p "Diff :" (buffer-string))))
    ;; Sans changement : pas de nouveau commit.
    (test-save-in f "un\n")
    (should (= 1 (test-git-count repo)))
    (test-save-in f "deux\n")
    (should (= 2 (test-git-count repo)))))

(ert-deftest my-autocommit/hors-racines ()
  "Objectif : fichier hors de my/autocommit-roots.
Attendu   : aucun commit.
Pourquoi  : on peut limiter les commits automatiques à certains dossiers."
  (let* ((repo (test-git-repo))
         (my/autocommit-roots (list (make-temp-file "ailleurs-" t))))
    (test-save-in (expand-file-name "n.txt" repo) "x\n")
    (should (= 0 (test-git-count repo)))))

(ert-deftest my-autocommit/trace-en-debug ()
  "Objectif : traces du mode debug.
Attendu   : « [autocommit] essai 1 » est écrit dans le fichier de traces.
Pourquoi  : pour comprendre pourquoi un commit n'a pas eu lieu."
  (let* ((my/autocommit-debug t)
         (my/autocommit-log-file (make-temp-file "ac-log-")))
    (my/autocommit--trace "essai %d" 1)
    (with-temp-buffer
      (insert-file-contents my/autocommit-log-file)
      (should (string-match-p "\\[autocommit\\] essai 1" (buffer-string))))))

;;;; Asynchrone

(ert-deftest my-autocommit/sauvegarde-sans-attendre ()
  "Objectif : caractère asynchrone.
Attendu   : juste après la sauvegarde, le commit est en cours et pas encore créé ; il existe ensuite.
Pourquoi  : la sauvegarde rend la main tout de suite (décision du 2026-12-06)."
  (let* ((repo (test-git-repo)) (f (expand-file-name "note.txt" repo)))
    (with-current-buffer (find-file-noselect f)
      (insert "un\n")
      (let ((after-save-hook nil)) (save-buffer))
      (my/autocommit-after-save)
      ;; la main est rendue tout de suite : le commit n'est pas encore fait
      (should (my/autocommit-en-cours-p repo))
      (should (= 0 (test-git-count repo)))
      (kill-buffer))
    (should (my/autocommit-attendre 20))
    (should-not (my/autocommit-en-cours-p repo))
    (should (= 1 (test-git-count repo)))))

(ert-deftest my-autocommit/sauvegardes-rapprochees-regroupees ()
  "Objectif : 4 sauvegardes rapides.
Attendu   : 1 ou 2 commits ; le dernier contient « quatre » ; rien ne reste à commiter.
Pourquoi  : un seul cycle par dépôt, les sauvegardes intermédiaires sont regroupées."
  (let* ((repo (test-git-repo)) (f (expand-file-name "note.txt" repo)))
    (with-current-buffer (find-file-noselect f)
      (dolist (contenu '("un\n" "deux\n" "trois\n" "quatre\n"))
        (erase-buffer) (insert contenu)
        (let ((after-save-hook nil)) (save-buffer))
        (my/autocommit-after-save))
      (kill-buffer))
    (should (my/autocommit-attendre 20))
    ;; un cycle + au plus une relance, qui embarque la dernière version
    (should (<= 1 (test-git-count repo) 2))
    (with-temp-buffer
      (call-process "git" nil t nil "-C" repo "show" "HEAD:note.txt")
      (should (equal (buffer-string) "quatre\n")))
    (with-temp-buffer
      (call-process "git" nil t nil "-C" repo "status" "--porcelain")
      (should (equal (buffer-string) "")))))

(ert-deftest my-autocommit/depots-independants ()
  "Objectif : deux dépôts en même temps.
Attendu   : les deux commits tournent et se terminent.
Pourquoi  : l'état est suivi par dépôt."
  (let ((a (test-git-repo)) (b (test-git-repo)))
    (my/autocommit-lancer a)
    (my/autocommit-lancer b)
    (should (my/autocommit-en-cours-p a))
    (should (my/autocommit-en-cours-p b))
    (should (my/autocommit-attendre 20))))

(ert-deftest my-autocommit/echec-ne-bloque-pas ()
  "Objectif : commit dans un dossier qui n'est pas un dépôt.
Attendu   : la chaîne se termine et le dossier n'est plus marqué en cours.
Pourquoi  : un échec de git ne doit pas bloquer les commits suivants."
  (let ((dir (make-temp-file "pas-un-depot-" t)))
    (my/autocommit-lancer dir)            ; git échoue : la chaîne se termine quand même
    (should (my/autocommit-attendre 20))
    (should-not (my/autocommit-en-cours-p dir))))

(ert-deftest my-autocommit/sortie-d-emacs ()
  "Objectif : fermeture d'Emacs pendant un commit.
Attendu   : le hook de sortie est installé et attend la fin du commit (1 commit créé).
Pourquoi  : on ne perd pas une sauvegarde en quittant Emacs."
  (let ((kill-emacs-hook nil) (after-save-hook nil))
    (load (expand-file-name "lisp/versionnement/my-autocommit" test-root) nil 'nomessage)
    (should (memq 'my/autocommit--avant-sortie kill-emacs-hook)))
  (let* ((repo (test-git-repo)))
    (with-temp-file (expand-file-name "x.txt" repo) (insert "x\n"))
    (my/autocommit-lancer repo)
    (my/autocommit--avant-sortie)
    (should-not (my/autocommit-en-cours-p))
    (should (= 1 (test-git-count repo)))))

