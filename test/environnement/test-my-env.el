;;; test-my-env.el --- my-log, my-env (profil d'environnement) -*- lexical-binding: t; -*-
(require 'test-helper)

;;;; my-log
(ert-deftest my-log/ecrit-dans-le-fichier ()
  "Objectif : journal de démarrage d'Emacs.
Attendu   : une ligne « date heure [INIT] bonjour 42 » est écrite dans le fichier de log.
Pourquoi  : pour comprendre un démarrage qui échoue."
  (let ((my/init-log-file (make-temp-file "init-log-")))
    (mylog "bonjour %s" 42)
    (with-temp-buffer
      (insert-file-contents my/init-log-file)
      (should (string-match-p
               "^[0-9-]+ [0-9:]+ \\[INIT\\] bonjour 42$" (buffer-string))))))

(ert-deftest my-log/ajoute-sans-ecraser ()
  "Objectif : deux messages successifs.
Attendu   : le fichier contient 2 lignes.
Pourquoi  : chaque démarrage complète le journal au lieu de l'effacer."
  (let ((my/init-log-file (make-temp-file "init-log-")))
    (mylog "un") (mylog "deux")
    (with-temp-buffer
      (insert-file-contents my/init-log-file)
      (should (= 2 (count-lines (point-min) (point-max)))))))

;;;; my-env
(ert-deftest my-env/quatre-profils ()
  "Objectif : table des profils.
Attendu   : 4 combinaisons (Windows ?, Perso ?) de 5 colonnes chacune.
Pourquoi  : chaque poste et chaque espace a ses dossiers."
  (should (= 4 (length my/env-profils)))
  (dolist (combo '((t t) (t nil) (nil t) (nil nil)))
    (should (= 5 (length (cdr (assoc combo my/env-profils)))))))

(ert-deftest my-env/profil-linux-perso ()
  "Objectif : profil du test : Linux, MY_ENV=PERSO.
Attendu   : dossiers sous ~/Repos/Perso/, Tmp = RoamNotes, base roam et index perso.
Pourquoi  : c'est le profil par défaut du bac à sable de test."
  (should (equal user-directory "~/Repos/"))
  (should (equal gtd-directory "~/Repos/Perso/"))
  (should (equal org-directory "~/Repos/Perso/RoamNotes/"))
  ;; Profil sans sous-dossiers : Tmp/Perso/Data = RoamNotes/
  (should (equal org-tmp-directory org-directory))
  (should (equal org-roam-db-location "~/org-roam-perso.db"))
  (should (equal org-id-locations-file "~/.orgids-perso")))

(ert-deftest my-env/abreviations-de-liens ()
  "Objectif : abréviations de liens Org.
Attendu   : db, img, DbTravail et DbPerso existent.
Pourquoi  : les liens [[db:…]] pointent vers les bases du profil."
  (dolist (k '("db" "img" "DbTravail" "DbPerso"))
    (should (assoc k org-link-abbrev-alist))))

(ert-deftest my-env/profil-windows-travail ()
  "Objectif : Windows (MINGW64), espace travail.
Attendu   : dossiers sous ~/OneDrive - Diagnostica Stago/GTD/, avec un Tmp/ séparé.
Pourquoi  : au travail, RoamNotes a des sous-dossiers Tmp/, Perso/, Data/."
  (let ((r (test-env-reload nil "MINGW64")))
    (should (equal (plist-get r :org) "~/OneDrive - Diagnostica Stago/GTD/RoamNotes/"))
    (should (equal (plist-get r :tmp) "~/OneDrive - Diagnostica Stago/GTD/RoamNotes/Tmp/"))))

(ert-deftest my-env/profil-white-theme-clair ()
  "Objectif : MY_ENV=WHITE.
Attendu   : thème clair, pas de lecture seule, dossiers de l'espace travail.
Pourquoi  : WHITE ne change que l'apparence."
  (let ((r (test-env-reload "WHITE" nil)))
    (should (eq (plist-get r :theme) 'doom-one-light))
    (should-not (plist-get r :ro))
    (should (equal (plist-get r :org) "~/Repos/Travail/RoamNotes/"))))

(ert-deftest my-env/profil-ro-lecture-seule ()
  "Objectif : MY_ENV=RO.
Attendu   : thème clair et lecture seule activés.
Pourquoi  : profil de consultation : on ne modifie rien par erreur."
  (let ((r (test-env-reload "RO" nil)))
    (should (eq (plist-get r :theme) 'doom-one-light))
    (should (plist-get r :ro))))
