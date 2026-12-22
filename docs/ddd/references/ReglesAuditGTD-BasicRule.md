# Objectif
Ce fichier définit exclusivement les règles formelles et absolues de mon organisation Org-mode.
Une violation constitue une erreur de conformité.
Ces règles représentent des conventions personnelles et ne doivent pas être remises en question par l'audit IA lors de l'analyse des fichiers opérationnels.

## Entrée

### Fichier `allTag.csv`

Le fichier `allTag.csv` est situé dans `org-directory` et possède la structure suivante :
```csv
@AbdelhalimBENJMILA;abdelhalim.benjmila@stago.com;personne;
```

Construire la variable `my-variable-all-tag`, consultable à la demande via la fonction `my-display-all-tag`.
Cette variable est construite uniquement au lancement d'Emacs, sans rechargement automatique lors des sauvegardes.

L'exemple signifie :
- TagActeur : `@AbdelhalimBENJMILA`
- TagContributeur : `AbdelhalimBENJMILA`
- Mail : `abdelhalim.benjmila@stago.com`
- TypeTag : `personne`

Si `allTag.csv` est absent, illisible ou invalide au démarrage, signaler une erreur de configuration. Ne pas considérer automatiquement tous les tags comme invalides du seul fait de cette erreur.

## Définitions normatives

### Tag

Un Tag est un tag au sens d'Org-mode, représenté notamment entre deux `:` à la fin d'un Heading. Pour les règles métier relatives aux tags, les tags hérités sont toujours pris en compte. Un tag hérité compte donc dans le nombre de TagActeur d'un Heading.

#### TagActeur

Tag déclaré dans la liste des tags avec `TypeTag = personne`, sous sa forme préfixée par `@`. Le `@` est obligatoire.

#### TagContributeur

Tag déclaré dans la liste des tags avec `TypeTag = personne`, sous sa forme sans `@`.

#### TagLocalisation

Tag déclaré dans la liste des tags avec `TypeTag = place`.

#### TagTemps

Tag déclaré dans la liste des tags avec `TypeTag = temps`.

#### TagContext

Tag déclaré dans la liste des tags avec `TypeTag = context`.

## Règles d'interprétation Org-mode

### TodoKeyword

Un TodoKeyword est un mot-clé Org-mode défini par `#+TODO:`.

### Heading

Un Heading est un titre Org-mode commençant par une ou plusieurs étoiles suivies d'un espace. Il peut ne pas avoir de TodoKeyword.

### HeadingDefini

Un Heading possédant un TodoKeyword reconnu, suivi d'un espace et d'un texte de titre non vide.

### HeadingProjet

Un HeadingDefini dont le TodoKeyword est `PROJET`.

### HeadingAction

Un HeadingDefini dont le TodoKeyword appartient à : `WAITING`, `DELEGATED`, `TODELEGATE`, `NEXT`, `SOMEDAY`.
Il s'agit d'une catégorie métier propre à cet audit : `TODO`, `HABIT` et `PROJET` en sont volontairement exclus.

### HeadingRecurrent

Un HeadingDefini dont le TodoKeyword est `HABIT`.

### Entry

Une Entry comprend le HeadingDefini, ses métadonnées et son Body, mais exclut ses sous-titres.

### Body

Le Body désigne uniquement le contenu directement associé au Heading, hors sous-titres. Pour la règle `CorpsNonVide`, un lien Org-mode constitue un contenu suffisant ; les seules métadonnées ne constituent pas un texte non vide.

### Children

Les Children sont les sous-titres directs d'un HeadingDefini, qu'ils aient ou non un TodoKeyword.

### Subtree

Le Subtree comprend le HeadingDefini parent et l'intégralité de ses descendants, à tous les niveaux.

### SubtreeContent

Le SubtreeContent comprend tout le contenu situé sous le HeadingDefini parent, y compris les métadonnées, les sous-titres et leurs contenus, mais exclut le HeadingDefini parent lui-même.

### Exclusion TOREVIEW

Les éléments appartenant au SubtreeContent d'un `TOREVIEW` sont exclus de tous les contrôles d'audit, y compris des contrôles structurels effectués depuis leurs ancêtres. Cette exclusion est prioritaire sur les autres règles. Le Heading `TOREVIEW` lui-même reste soumis à ses propres règles.

### Semaine

Une semaine est définie du lundi au dimanche.

Pour `SCHEDULED`, `DEADLINE` ou un timestamp :

- Avant cette semaine / DatePass : date strictement antérieure au lundi de la semaine courante.
- Cette semaine / DateCurrentWeek : date comprise entre le lundi et le dimanche de la semaine courante, bornes incluses.
- Après cette semaine / DateFutur : date strictement postérieure au dimanche de la semaine courante.

## Règle TodoKeyword DONE

- `RULE-DONE-AucuneRegle` : pas de règle spécifique à ce TodoKeyword.

## Règles TodoKeyword AREA

- `RULE-AREA-ObjectifUniqueEnPremier` : toute AREA doit posséder un unique OBJECTIF parmi ses Children directs, placé en premier. Les OBJECTIF de descendants indirects ne comptent pas pour cette unicité.
- `RULE-AREA-ChildrenAutorises` : les Children d'une AREA sont uniquement des `OBJECTIF`, `HABIT`, `AREA`, `PROJET`, `NEXT`, `WAITING`, `DELEGATED` et `TODELEGATE`. Tout autre Child direct (`SOMEDAY`, `TODO`, `DONE`, `TOREVIEW`, Heading sans TodoKeyword) est une violation. (Décision du 2026-12-22, ADR-0017 ; assouplit celle du 2026-12-06.)
- `RULE-AREA-ActionSansChildren` : une action (`NEXT`, `WAITING`, `DELEGATED`, `TODELEGATE`) placée directement sous une AREA n'a aucun Child direct avec TodoKeyword. Si elle en a, c'est un PROJET. Un Child sans TodoKeyword (note) est permis.

## Règles TodoKeyword OBJECTIF

- `RULE-OBJECTIF-CorpsNonVide` : tout OBJECTIF doit contenir un texte non vide dans son Body au sens Org-mode. Un lien Org-mode seul satisfait cette condition ; les seules métadonnées ne suffisent pas.
- `RULE-OBJECTIF-SansPlanification` : pas de `SCHEDULED` ni de `DEADLINE`.
- `RULE-OBJECTIF-SansChildren` : un OBJECTIF ne doit pas contenir de Children.

## Règles TodoKeyword PROJET

- `RULE-PROJECT-ObjectifUniqueEnPremier` : tout PROJET doit posséder un unique OBJECTIF parmi ses Children directs, placé en premier. Les OBJECTIF de descendants indirects ne comptent pas pour cette unicité.
- `RULE-PROJECT-AppartenanceAreaFacultative` : un PROJET peut appartenir ou non à une AREA.
- `RULE-PROJECT-SansAreaEnfant` : un PROJET ne peut pas contenir d'AREA dans son SubtreeContent, sous réserve de l'exclusion prioritaire TOREVIEW.
- `RULE-PROJECT-Deadline` : un PROJET doit avoir un DEADLINE DateCurrentWeek ou DateFutur

## Règles TodoKeyword NEXT

- `RULE-NEXT-SansDate` : `SCHEDULED` et `DEADLINE` sont facultatifs.
- `RULE-NEXT-PlanificationFuturObligatoire` : si `SCHEDULED` et/ou `DEADLINE` sont présents, chacune des dates présentes doit être une DateFutur.

## Règles TodoKeyword TODO

- `RULE-TODO-Planification` : ne doit pas avoir de `SCHEDULED` ou `DEADLINE`.

## Règles TodoKeyword WAITING

- `RULE-WAITING-TagActeurUnique` : doit posséder exactement un TagActeur, tags hérités compris ; les tags des autres types restent autorisés.
- `RULE-WAITING-PlanificationObligatoire` : doit posséder un `SCHEDULED` ou `DEADLINE`.

## Règles TodoKeyword DELEGATED

- `RULE-DELEGATED-TagActeurUnique` : doit posséder exactement un TagActeur, tags hérités compris ; les tags des autres types restent autorisés.
- `RULE-DELEGATED-PlanificationObligatoire` : doit posséder un `SCHEDULED` ou `DEADLINE`.

## Règles TodoKeyword TODELEGATE

- `RULE-TODELEGATE-TagActeurUnique` : doit posséder exactement un TagActeur, tags hérités compris ; les tags des autres types restent autorisés.
- `RULE-TODELEGATE-PlanificationObligatoire` : doit posséder un `SCHEDULED` ou `DEADLINE`.

## Règles TodoKeyword SOMEDAY

- `RULE-SOMEDAY-SansPlanification` : ne doit pas posséder de `SCHEDULED` ni de `DEADLINE`.

## Règles TodoKeyword HABIT

- `RULE-HABIT-ScheduledAvecRepetition` : doit posséder un `SCHEDULED` ou `DEADLINE` avec un répétiteur Org-mode (`+`, `++`, `.+`), par exemple `SCHEDULED: <2026-11-20 ven. +1w>`; `DEADLINE: <2027-11-20 ven. +3m>`
- `RULE-HABIT-ProjetPasUniquementHabit` : tout PROJET doit contenir au moins un HeadingAction dans son SubtreeContent, en plus de son OBJECTIF obligatoire. Les headings sans TodoKeyword ne comptent pas comme HeadingAction. Les descendants exclus par TOREVIEW ne comptent pas.

## Règles TodoKeyword TOREVIEW

- `RULE-TOREVIEW-Format` : le format est `** TOREVIEW [date]texte`, quel que soit le nombre d'étoiles. Exemple : `***** TOREVIEW [2026-11-25 mer. 13:40]Exemple de texte`. La date est appelée `TOREVIEW_Date`.
- `RULE-TOREVIEW-BodyAucuneRegle` : aucune règle ne s'applique au Body ni au SubtreeContent de TOREVIEW. Cette exclusion est prioritaire, y compris pour les contrôles réalisés depuis les ancêtres.
- `RULE-TOREVIEW-DateReview` : `TOREVIEW_Date` doit être dans la semaine actuelle.

## Règles Tag

- `RULE-TAG-TagDeclareDansListe` : tout tag doit être défini dans `my-variable-all-tag`, avec ou sans `@`. Aucune exception n'est autorisée. Les règles métier de tags tiennent compte de l'héritage ; une erreur de configuration de `allTag.csv` ne doit pas provoquer une violation artificielle pour chaque tag.
