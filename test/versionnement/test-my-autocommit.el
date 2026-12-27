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

(defun test-git-message (dir)
  "Message du dernier commit de DIR."
  (with-temp-buffer
    (call-process "git" nil t nil "-C" dir "log" "-1" "--format=%B")
    (string-trim (buffer-string))))

(defun test-git-ecrire (dir &rest fichiers)
  "Écrit FICHIERS (nom contenu nom contenu…) dans DIR, puis attend le commit."
  (while fichiers
    (let ((coding-system-for-write 'utf-8-unix))
      (with-temp-file (expand-file-name (pop fichiers) dir) (insert (pop fichiers)))))
  (my/autocommit-lancer dir)
  (should (my/autocommit-attendre 20)))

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
Attendu   : 1er commit « auto: note.txt (+1 -0) » avec la ligne modifiée ; même contenu : pas de commit ; nouveau contenu : 2e commit.
Pourquoi  : un commit par vrai changement, avec un message qui dit quoi."
  (let* ((repo (test-git-repo)) (f (expand-file-name "note.txt" repo)))
    (test-save-in f "un\n")
    (should (= 1 (test-git-count repo)))
    (with-temp-buffer
      (call-process "git" nil t nil "-C" repo "log" "-1" "--format=%B")
      (should (string-match-p "\\`auto: note.txt (\\+1 -0)" (buffer-string)))
      (should (string-match-p "^  \\+un$" (buffer-string))))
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

(ert-deftest my-autocommit/echec-signale-une-fois ()
  "Objectif : commit impossible (.git/index.lock resté en place), hors mode debug.
Attendu   : un seul avertissement pour deux échecs ; après un commit réussi, un nouvel échec est de nouveau signalé.
Pourquoi  : un échec ne doit pas passer inaperçu, sans déranger à chaque sauvegarde (INV-GIT-13)."
  (let* ((repo (test-git-repo)) (verrou (expand-file-name ".git/index.lock" repo))
         (my/autocommit-debug nil) avertissements)
    (cl-letf (((symbol-function 'display-warning)
               (lambda (_type message &rest _) (push message avertissements))))
      (with-temp-file verrou)
      (test-git-ecrire repo "a.txt" "un\n")
      (test-git-ecrire repo "a.txt" "deux\n")
      (should (= 0 (test-git-count repo)))
      (should (= 1 (length avertissements)))
      (should (string-match-p (regexp-quote repo) (car avertissements)))
      (should (string-match-p "index\\.lock" (car avertissements)))
      ;; verrou retiré : la sauvegarde suivante commite, sans avertissement
      (delete-file verrou)
      (test-git-ecrire repo "a.txt" "trois\n")
      (should (= 1 (test-git-count repo)))
      (should (= 1 (length avertissements)))
      ;; nouvel échec : signalé de nouveau
      (with-temp-file verrou)
      (test-git-ecrire repo "a.txt" "quatre\n")
      (should (= 2 (length avertissements))))))

(ert-deftest my-autocommit/reussite-silencieuse ()
  "Objectif : commit réussi, puis sauvegarde sans changement.
Attendu   : aucun avertissement.
Pourquoi  : en fonctionnement normal, le commit automatique ne dérange pas."
  (let ((repo (test-git-repo)) avertissements)
    (cl-letf (((symbol-function 'display-warning)
               (lambda (_type message &rest _) (push message avertissements))))
      (test-git-ecrire repo "a.txt" "un\n")
      (test-git-ecrire repo)
      (should (= 1 (test-git-count repo)))
      (should-not avertissements))))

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

;;;; Message court (les cas simples sont dans exemples/messages.org)

(ert-deftest my-autocommit/message-limite-les-lignes ()
  "Objectif : gros fichier à côté d'un petit.
Attendu   : 2 lignes citées puis « … 3 autre(s) ligne(s) » ; le petit fichier reste détaillé.
Pourquoi  : la limite est par fichier, un gros fichier ne cache pas les autres."
  (let ((repo (test-git-repo)) (my/autocommit-max-lignes 2))
    (test-git-ecrire repo "a.txt" "1\n2\n3\n4\n5\n" "b.txt" "petit\n")
    (should (equal (test-git-message repo)
                   (concat "auto: a.txt, b.txt (+6 -0)\n\n"
                           "a.txt (+5 -0)\n  +1\n  +2\n  … 3 autre(s) ligne(s)\n\n"
                           "b.txt (+1 -0)\n  +petit")))))

(ert-deftest my-autocommit/message-limite-les-fichiers ()
  "Objectif : commit de nombreux fichiers.
Attendu   : 2 noms dans le titre, 2 fichiers détaillés, puis « … 1 autre(s) fichier(s) ».
Pourquoi  : le message reste court, même après un gros changement."
  (let ((repo (test-git-repo)) (my/autocommit-max-fichiers 2) (my/autocommit-style 'resume))
    (test-git-ecrire repo "a.txt" "a\n" "b.txt" "b\n" "c.txt" "c\n")
    (should (equal (test-git-message repo)
                   (concat "auto: a.txt, b.txt et 1 autre(s) (+3 -0)\n\n"
                           "a.txt (+1 -0)\n\nb.txt (+1 -0)\n\n… 1 autre(s) fichier(s)")))))

(ert-deftest my-autocommit/message-limite-la-largeur ()
  "Objectif : très longue ligne.
Attendu   : la ligne est coupée à 10 caractères et finit par « … ».
Pourquoi  : un long paragraphe ne remplit pas le message."
  (let ((repo (test-git-repo)) (my/autocommit-max-largeur 10))
    (test-git-ecrire repo "a.txt" (concat (make-string 50 ?x) "\n"))
    (should (string-suffix-p "\n  +xxxxxxxx…" (test-git-message repo)))))

(ert-deftest my-autocommit/message-noms-accentues ()
  "Objectif : nom de fichier avec accent et espace, dans un sous-dossier.
Attendu   : le nom est lisible dans le titre, le chemin complet dans le détail.
Pourquoi  : sans réglage, git écrit « \\303\\240 » à la place de « à »."
  (let ((repo (test-git-repo)))
    (make-directory (expand-file-name "Tmp" repo))
    (test-git-ecrire repo "Tmp/à classer.txt" "été\n")
    (should (equal (test-git-message repo)
                   "auto: à classer.txt (+1 -0)\n\nTmp/à classer.txt (+1 -0)\n  +été"))))

(ert-deftest my-autocommit/message-suppression-renommage-binaire ()
  "Objectif : changements sans ligne ajoutée.
Attendu   : fichier supprimé : ses lignes en « - » ; renommage et binaire : (+0 -0).
Pourquoi  : ces changements sont commités et nommés eux aussi."
  (let ((repo (test-git-repo)))
    (test-git-ecrire repo "a.txt" "un\n" "b.txt" "deux\n")
    (delete-file (expand-file-name "a.txt" repo))
    (test-git-ecrire repo)
    (should (equal (test-git-message repo) "auto: a.txt (+0 -1)\n\na.txt (+0 -1)\n  -un"))
    (rename-file (expand-file-name "b.txt" repo) (expand-file-name "c.txt" repo))
    (test-git-ecrire repo "d.bin" (string 0 1 2 0))
    (should (equal (test-git-message repo)
                   "auto: c.txt, d.bin (+0 -0)\n\nc.txt (+0 -0)\n\nd.bin (+0 -0)"))))

(ert-deftest my-autocommit/message-ignore-la-config-git ()
  "Objectif : options de diff personnelles (diff.noprefix, color.ui).
Attendu   : le même message qu'avec la configuration par défaut.
Pourquoi  : le message ne doit pas dépendre du poste (Windows / Linux)."
  (let ((repo (test-git-repo)))
    (dolist (o '(("diff.noprefix" "true") ("color.ui" "always")))
      (apply #'call-process "git" nil nil nil "-C" repo "config" o))
    (test-git-ecrire repo "a.txt" "un\n")
    (should (equal (test-git-message repo) "auto: a.txt (+1 -0)\n\na.txt (+1 -0)\n  +un"))))
