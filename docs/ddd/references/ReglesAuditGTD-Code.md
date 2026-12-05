## Objectif

Ce fichier décrit la fonction Emacs Lisp à développer pour auditer les fichiers Org-mode selon les règles ci-dessous.
La fonction doit s'exécuter après chaque sauvegarde d'un fichier Org-mode, en utilisant prioritairement les fonctionnalités natives d'Org-mode. Les violations ne bloquent jamais la sauvegarde.

Les diagnostics sont affichés dans le buffer `*GTD-Error*`, avec pour chaque violation : fichier, numéro de ligne, identifiant de règle et description. 
## Format de sortie erreur
chaque erreur est sous le format : 'lien dans le fichier|numéro erreur|explication'
lorsque je navige dans ce buffer `*GTD-Error*`, visualise en surbrillance la ligne dans le fichier en erreur comme le fait F (Follow mode) dans org-agenda


#### Générer un ZIP contenant

- Des fichiers d'exemple conformes et non conformes pour chaque règle contrôlable (une violation de règle dans les exemples non conformes).
- Un script d'exécution des tests automatisés, vérifiant les violations attendues.

## Entrée
utilise le fichier ReglesAuditGTD-BasicRule.md
