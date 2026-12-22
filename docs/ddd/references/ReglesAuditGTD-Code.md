## Objectif

Ce fichier décrit la fonction Emacs Lisp à développer pour auditer les fichiers Org-mode selon les règles ci-dessous.
La fonction s'exécute à la demande (`M-x gtd-audit-buffer`), sur n'importe quel buffer en Org-mode, sans raccourci et sans exécution automatique à la sauvegarde (décision du 2026-12-06). Elle utilise prioritairement les fonctionnalités natives d'Org-mode.

Les diagnostics sont affichés dans le buffer `*GTD-Error*`, avec pour chaque violation : fichier, numéro de ligne, identifiant de règle et description. 
## Format de sortie erreur
chaque erreur est sous le format : 'lien dans le fichier|numéro erreur|explication'
lorsque je navige dans ce buffer `*GTD-Error*`, visualise en surbrillance la ligne dans le fichier en erreur comme le fait F (Follow mode) dans org-agenda
la touche `r` dans ce buffer relance `gtd-audit-buffer` sur le fichier audité pour mettre à jour les erreurs


#### Générer un ZIP contenant

- Des fichiers d'exemple conformes et non conformes pour chaque règle contrôlable (une violation de règle dans les exemples non conformes).
- Un script d'exécution des tests automatisés, vérifiant les violations attendues.

## Entrée
utilise le fichier ReglesAuditGTD-BasicRule.md
