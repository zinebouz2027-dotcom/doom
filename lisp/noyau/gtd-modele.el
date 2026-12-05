;;; gtd-modele.el --- Noyau partagé du Domain GTD -*- lexical-binding: t; -*-

;; Shared Kernel (voir docs/ddd/strategique/03-langage-omnipresent.org).
;; Les groupes de TodoKeyword utilisés par plusieurs contextes bornés sont
;; définis ICI et seulement ici : AuditFormel, Pilotage et couche MCP les
;; réutilisent au lieu de recopier leurs propres listes.

(defconst gtd-modele-heading-action
  '("WAITING" "DELEGATED" "TODELEGATE" "NEXT" "SOMEDAY")
  "TodoKeyword d'un HeadingAction (catégorie de l'AuditFormel).
TODO, HABIT et PROJET en sont volontairement exclus.")

(defconst gtd-modele-heading-delegation
  '("WAITING" "DELEGATED" "TODELEGATE")
  "TodoKeyword d'un HeadingDelegation : TagActeur unique et Planification requis.")

(defconst gtd-modele-heading-suivi
  '("NEXT" "DELEGATED" "TODELEGATE" "WAITING" "HABIT")
  "TodoKeyword d'un HeadingSuivi : actions comptées dans le BilanProjet de l'agenda.
Différent de `gtd-modele-heading-action' : HABIT y est, SOMEDAY n'y est pas.")

(defconst gtd-modele-heading-structure '("AREA" "OBJECTIF" "PROJET")
  "TodoKeyword d'un HeadingStructure (ossature verticale).")

(defconst gtd-modele-todo-keywords
  '("TODO" "NEXT" "TODELEGATE" "DELEGATED" "WAITING" "SOMEDAY" "HABIT"
    "PROJET" "AREA" "OBJECTIF" "TOREVIEW" "|" "DONE")
  "Séquence #+TODO: recommandée pour les fichiers GTD (TodoKeywordOuvert | TodoKeywordTermine).")

(provide 'gtd-modele)
;;; gtd-modele.el ends here
