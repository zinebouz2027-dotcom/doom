# Consignes pour Claude — configuration Doom Emacs

Configuration Doom Emacs d'un système GTD en Org mode. Langue de travail : français.

## À chaque modification du code
Dans la même PR, mettre à jour :
1. le code (`lisp/<sous-domaine>/`) ;
2. la spécification DDD (`docs/ddd/`), seule spécification du projet ;
3. la documentation (`README.org`, `docs/`) si elle décrit ce qui change ;
4. les tests et leurs exemples (`test/<sous-domaine>/`), voir `test/README.org` ;
5. le registre ADR, si la modification est principale (voir ci-dessous).

Puis lancer `sh test/runTest.sh` et ouvrir une PR vers `main`. Ne pas pousser directement sur `main`.

## Registre ADR : `docs/ddd/transverse/adr.org`
Une modification est **principale** si elle touche plusieurs modules, l'emplacement ou le format des
fichiers, une règle GTD ou un outil, ou si une autre solution raisonnable a été écartée. Une correction
de bug ou un réglage d'affichage isolé ne l'est pas. En cas de doute, demander à l'utilisateur.

Pour chaque modification principale :
1. **Poser la question à l'utilisateur avant d'écrire l'ADR** : proposer un brouillon (contexte,
   décision, conséquences), puis lui demander le motif et ce qu'il veut y mettre.
2. Attendre sa réponse, puis ajouter l'ADR et sa ligne d'index dans la même PR, selon le modèle du fichier.
3. Ne jamais inventer un motif : sans réponse, écrire « non consigné ».
4. Si une décision change, créer un nouvel ADR qui remplace l'ancien ; ne pas réécrire l'ancien,
   seulement passer son statut à « Remplacée par ADR-NNNN ».

## Conventions
- Garder les termes du Domain en PascalCase (`TagActeur`, `ActionDuJour`…), définis dans
  `docs/ddd/strategique/03-langage-omnipresent.org`.
- `docs/ddd/references/` contient les règles GTD de l'utilisateur : elles priment sur le code.
- Respecter les deux phases de chargement de `config.el` (INV-ARCH-1).
- Documentation en Org mode, sauf ce fichier.
