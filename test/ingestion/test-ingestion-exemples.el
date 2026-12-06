;;; test-ingestion-exemples.el --- InboxMail : spécification par l'exemple -*- lexical-binding: t; -*-
;;
;; Les cas sont dans test/ingestion/exemples/, lisibles sans Lisp :
;;   cas-NN-entree.txt   InboxMail exporté d'Outlook, avant le tri ; son en-tête
;;                       explique le cas (# OBJECTIF, # ATTENDU, # POURQUOI)
;;   cas-NN-attendu.txt  le même fichier après le tri (fab/trie-inbox-mail) ;
;;                       {{...}} remplace l'heure du tri, qui change à chaque fois
;;   allTag.csv          les personnes connues : @Bob, @Alice, et une adresse sans tag
(require 'test-helper)

(defconst test-ingestion-exemples (test-exemple-dir "ingestion"))

(defun test-ingestion-cas ()
  "Numéros des cas (\"01\", \"02\"…)."
  (mapcar (lambda (f) (substring (file-name-nondirectory f) 4 6))
          (directory-files test-ingestion-exemples t "\\`cas-[0-9][0-9]-entree\\.txt\\'")))

(defun test-ingestion-fichier (cas suffixe)
  (expand-file-name (format "cas-%s-%s.txt" cas suffixe) test-ingestion-exemples))

(ert-deftest ingestion-exemples/chaque-cas-est-explique ()
  "Objectif : chaque cas d'entrée explique ce qu'il vérifie et a son résultat attendu.
Attendu   : lignes # OBJECTIF, # ATTENDU et # POURQUOI présentes ; fichier -attendu présent.
Pourquoi  : un humain doit pouvoir vérifier le tri en comparant les deux fichiers."
  (should (test-ingestion-cas))
  (dolist (cas (test-ingestion-cas))
    (ert-info (cas)
      (dolist (cle '("OBJECTIF" "ATTENDU" "POURQUOI"))
        (should (test-exemple-entete (test-ingestion-fichier cas "entree") cle)))
      (should (file-exists-p (test-ingestion-fichier cas "attendu"))))))

(ert-deftest ingestion-exemples/tri-conforme-a-l-attendu ()
  "Objectif : trier chaque cas-NN-entree.txt.
Attendu   : le résultat est exactement cas-NN-attendu.txt (à l'heure du tri près).
Pourquoi  : chaque cas montre une règle du tri : délégation, action à moi, adresse
            inconnue conservée, adresse sans tag, plusieurs personnes, Body vide,
            en-têtes de mail transféré (voir l'en-tête de chaque cas)."
  (let ((fab-inbox-alltag-file (expand-file-name "allTag.csv" test-ingestion-exemples)))
    (dolist (cas (test-ingestion-cas))
      (let ((attendu (test-exemple-lire (test-ingestion-fichier cas "attendu")))
            (obtenu (with-temp-buffer
                      (insert (test-exemple-sans-commentaires
                               (test-exemple-lire (test-ingestion-fichier cas "entree"))))
                      (fab/trie-inbox-mail)
                      (buffer-substring-no-properties (point-min) (point-max)))))
        (ert-info ((format "cas %s — %s\n--- obtenu ---\n%s" cas
                           (test-exemple-entete (test-ingestion-fichier cas "entree") "OBJECTIF")
                           obtenu))
          (should (test-exemple-conforme-p attendu obtenu)))))))
