# Brief complet — Projet 9 : optimiser l'application Salesforce de Fasha

## 1. Le scénario

Tu es développeur Salesforce junior chez **SFQUAL**, un cabinet de conseil. Le client, **Fasha**, distribue des vêtements (Europe, États-Unis, APEC, 350 salariés). Il utilise Salesforce pour gérer ses comptes clients, ses contacts, l'historique des échanges et ses commandes.

Son application est lente et pleine de bugs, et le code est mal organisé. Ton manager Alex te confie la mission de la remettre en état. C'est un **cas fictif** : le code d'origine est volontairement mauvais, et c'est à toi de le diagnostiquer, de le corriger, de l'améliorer, puis de le prouver.

Interlocuteurs de la note de cadrage : Hélène Xi (commanditaire), Juliette Estanger (coordinatrice). Budget annoncé : 35 000 €.

## 2. Le modèle de données

```
Compte (Account)
  └─ champ Chiffre_d_affaire__c : total des commandes activées du compte
       │
Commande (Order)
  ├─ TotalAmount     : calculé par Salesforce = somme des lignes
  ├─ ShipmentCost__c : frais de livraison (saisi)
  ├─ NetAmount__c    : TotalAmount - ShipmentCost__c (calculé par notre code)
  └─ Status          : Draft (brouillon) → Activated (commande validée)
       │
Ligne de commande (OrderItem)
  └─ UnitPrice × Quantity, prix copié depuis le produit au moment de la saisie
       │
Produit (Product2) + prix catalogue (PricebookEntry)
```

Point clé : le prix est **copié** sur la ligne de commande. Si le prix du produit change ensuite, les commandes existantes ne bougent pas. Le chiffre d'affaires d'une commande activée ne doit donc **jamais** changer quand un prix produit change.

## 3. Les notions Salesforce à maîtriser

| Notion | Explication simple |
|---|---|
| **Apex** | Le langage de programmation de Salesforce, proche de Java. |
| **Trigger** | Code qui s'exécute automatiquement quand un enregistrement est créé ou modifié. `before update` agit avant la sauvegarde (on peut modifier l'enregistrement sans DML) ; `after update` agit après (pour mettre à jour d'autres objets). |
| **SOQL** | Le langage de requête, l'équivalent du SQL. |
| **DML** | Une écriture en base : `insert`, `update`, `delete`. |
| **Governor limits** | Limites imposées par transaction : 100 requêtes SOQL, 150 DML, 10 s de CPU. Les dépasser fait planter tout le traitement. |
| **Bulkification** | Écrire le code pour traiter une liste d'enregistrements d'un coup, sans requête ni DML dans une boucle. Indispensable car Data Loader et les intégrations envoient les données par lots de 200. |
| **Data Loader** | Outil d'import/export de masse. Il déclenche les triggers sur des lots de 200 enregistrements. |
| **Batch Apex** | Traitement asynchrone qui découpe un gros volume en lots (*chunks*), chacun avec ses propres limites. Trois méthodes : `start` (quoi traiter), `execute` (traiter un lot), `finish` (après le dernier lot). |
| **LWC** | Lightning Web Component : un composant d'interface (HTML + JavaScript) affiché sur une page Salesforce. Il appelle Apex via une méthode `@AuraEnabled`. |
| **Classe de test** | Code annoté `@IsTest` qui vérifie le comportement. Salesforce exige **75 % de couverture** pour déployer en production. Un bon test contient des **assertions** (`Assert.areEqual`). |
| **TestDataFactory** | Classe de test réutilisable qui fabrique les données de test (comptes, produits, commandes…). |
| **with / without sharing** | `with sharing` respecte la visibilité des enregistrements de l'utilisateur ; `without sharing` voit tout. |
| **Permission set** | Ensemble de droits attribué à un utilisateur, par exemple l'accès à des champs. |
| **CI/CD** | Intégration et déploiement continus : à chaque fusion de code, un robot (GitHub Actions) lance les tests et déploie automatiquement sur Salesforce. |
| **sfdx-git-delta** | Plugin qui calcule uniquement les fichiers modifiés entre deux versions Git, pour ne déployer que ce qui a changé. |
| **RunLocalTests** | Option de déploiement qui exécute tous les tests de l'org (hors packages installés). Exigée par la note de cadrage. |

## 4. Le code d'origine, classe par classe : ce qu'il faisait et ce qui n'allait pas

### `UpdateAccountCA.trigger` — mise à jour du chiffre d'affaires du compte
- **But :** quand une commande change, ajouter son montant au chiffre d'affaires du compte.
- **Problèmes :**
  1. **Requête SOQL et `update` dans la boucle `for`.** Avec 101 commandes dans la même transaction : `Too many SOQL queries: 101`. C'est l'erreur « compte avec plus de 100 commandes » de la note.
  2. **Aucun filtre sur le statut.** Il additionnait à **chaque** modification, même d'un brouillon, donc le montant était compté plusieurs fois.
  3. Si `Chiffre_d_affaire__c` était vide, l'addition plantait (`NullPointerException`).

### `CalculMontant.trigger` — calcul de `NetAmount__c`
- **But :** `NetAmount__c = TotalAmount - ShipmentCost__c`.
- **Problème :** il lisait seulement `trigger.new[0]`, le **premier** enregistrement. Avec Data Loader (lots de 200), seule la première commande de chaque lot était calculée. C'est exactement le bug décrit. Il plantait aussi si `ShipmentCost__c` était vide.

### `MyTeamOrdersController.cls` — contrôleur du LWC
- **But :** renvoyer au composant le total des commandes du compte affiché.
- **Problèmes :** la requête `SELECT SUM(TotalAmount) FROM Order` n'avait **aucun filtre**. Elle additionnait toutes les commandes de toute l'org, sans paramètre de compte et sans filtre sur `Activated`. La classe était en `without sharing`.

### LWC `orders` — bandeau du total sur la page Compte
- **But :** afficher en vert « Total des Commandes : X », ou en rouge un message d'erreur si le total est vide ou nul.
- **Problèmes :**
  - le JavaScript n'appelait pas la méthode Apex : `fetchSumOrders` était vide, donc aucun montant ;
  - le HTML affichait les **deux** bandeaux en même temps, sans condition ;
  - le fichier `js-meta.xml` n'avait pas de `targets`, donc le composant ne pouvait pas être placé sur une page Compte.

### `UpdateAllAccounts.cls` — batch
- **But :** recalculer le chiffre d'affaires de tous les comptes, par exemple après une migration de données.
- **Problèmes :**
  - `start` sélectionnait **tous** les comptes, y compris ceux sans commande ;
  - `execute` ne faisait **rien** ;
  - `global` était inutile.

### `testUpdateAllAccounts.cls` — test
- **Problèmes :**
  - aucune assertion : il ne vérifiait rien ;
  - pas de `Test.startTest()` / `stopTest()` ;
  - la commande était créée sans `Status`, `EffectiveDate` ni `Pricebook2Id`, donc le test échouait dès l'insertion ;
  - son nom ne respectait pas les conventions (minuscule en tête).

### `.github/workflows/main_deploy` — pipeline CI/CD
- **Problèmes :**
  - le fichier n'avait pas l'extension `.yml`, donc GitHub l'ignorait ;
  - les étapes d'authentification Salesforce, de calcul du delta et de déploiement étaient vides (« A faire »).

### Problèmes transverses
- Noms incohérents : mélange français/anglais, minuscules en tête.
- Logique métier écrite directement dans les triggers.
- Deux triggers sur le même objet, donc ordre d'exécution non maîtrisé.
- Tests sans valeur et pas de TestDataFactory.

## 5. Ce que tu dois livrer

| # | Livrable | Format |
|---|---|---|
| 1 | Rapport de tests et de couverture de code, avec captures d'écran | PDF |
| 2 | Lien vers le dépôt GitHub du code corrigé et refactorisé | PDF contenant le lien |
| 3 | Rapport de performance avec mesures avant/après, dont l'efficacité énergétique | PDF |
| 4 | Pipeline CI/CD dans GitHub Actions, avec son lien | PDF contenant le lien |
| 5 | Documentation technique : tests, couverture, performance, guide du pipeline, bonnes pratiques | PDF |

Avant de déposer, il faut cocher la **fiche d'autoévaluation** (voir section 8).

## 6. Les 6 étapes du parcours et où on en est

| Étape | Contenu | État |
|---|---|---|
| 1. Analyser | Lister les bugs, trouver leur cause, prioriser | ✅ Fait — `docs/01-analyse-problematiques.md` |
| 2. Corriger | Triggers, NetAmount, LWC, tests | ✅ Fait — `docs/02-resultats-corrections.md` |
| 3. Refactoriser | Structure, nommage, lint | ✅ Fait — `docs/03-refactorisation.md` |
| 4. Optimiser | Batch, mesures avant/après | ✅ Fait — `docs/04-performance.md` |
| 5. CI/CD | Workflow GitHub Actions | ⏳ À faire |
| 6. Documenter | PDF finaux | ⏳ À faire |

## 7. Le code actuel, classe par classe

```
OrderTrigger (un seul trigger sur Order : before update + after update)
  └─ OrderTriggerHandler
       ├─ OrderService.computeNetAmounts()            → NetAmount__c
       └─ OrderService.getAccountIdsWithActivationChange()
            └─ AccountRevenueService.updateRevenue()  → Chiffre_d_affaire__c
AccountRevenueBatch ─────────────────────────────────┘ (réutilise le même service)
AccountOrdersController.getActivatedOrdersTotal() ← LWC accountOrdersTotal
```

| Fichier | Rôle |
|---|---|
| `OrderTrigger.trigger` | Point d'entrée unique pour les commandes. Il ne contient aucune logique : il appelle le handler selon le moment (avant ou après la sauvegarde). Remplace les deux anciens triggers. |
| `OrderTriggerHandler.cls` | Aiguillage. Avant la sauvegarde, il calcule les montants nets ; après, il recalcule le chiffre d'affaires des comptes concernés. |
| `OrderService.cls` | Règles métier des commandes. `computeNetAmounts` calcule `NetAmount__c` pour **toutes** les commandes reçues, un champ vide comptant pour 0. `getAccountIdsWithActivationChange` renvoie les comptes dont une commande est passée à « Activated », ou l'a quittée. Contient la constante `STATUS_ACTIVATED`. |
| `AccountRevenueService.cls` | Calcule le chiffre d'affaires : **une** requête qui additionne les commandes activées par compte, **une** mise à jour pour tous les comptes. En `without sharing`, pour inclure toutes les commandes même celles que l'utilisateur ne voit pas, comme le faisait l'ancien trigger. |
| `AccountRevenueBatch.cls` | Batch à lancer à la demande, lors d'une migration. `start` ne prend que les comptes avec au moins une commande activée ; `execute` appelle `AccountRevenueService`. |
| `AccountOrdersController.cls` | Contrôleur du LWC. `getActivatedOrdersTotal(accountId)` renvoie le total des commandes **activées** du compte, ou 0. Il respecte les droits de l'utilisateur (`with sharing`, `WITH USER_MODE`) et est mis en cache (`cacheable=true`). |
| LWC `accountOrdersTotal` | Appelle le contrôleur pour le compte affiché. Total supérieur à 0 : bandeau vert « Total des Commandes : X ». Sinon : bandeau rouge d'erreur. Placé sur les pages Compte. |
| `TestDataFactory.cls` | Fabrique les données de test : comptes, produit et prix, commandes, lignes, activation. |
| Permission set `Order_Revenue_Access` | Donne accès aux 3 champs personnalisés. Sans lui, personne ne les voit dans une org neuve. |

### Les tests (14 tests Apex et 3 tests Jest)

| Classe de test | Ce qu'elle vérifie |
|---|---|
| `OrderServiceTest` | `NetAmount__c` correct pour une commande, pour **200** commandes d'un coup (cas Data Loader), et avec un coût de livraison vide. |
| `OrderTriggerHandlerTest` | Chiffre d'affaires mis à jour à l'activation ; pas de changement pour un brouillon ; pas de double comptage ; **150** commandes sans erreur (ancien bug des 100 commandes). |
| `AccountRevenueServiceTest` | Rien à faire si aucun compte ; remise à 0 sans commande activée ; un changement de prix produit ne modifie pas le chiffre d'affaires. |
| `AccountRevenueBatchTest` | Le batch recalcule le bon montant ; il ignore les comptes sans commande activée. |
| `AccountOrdersControllerTest` | Ne compte que les commandes activées **du compte demandé** ; renvoie 0 si le compte n'a aucune commande. |
| Jest `accountOrdersTotal.test.js` | Bandeau vert si total supérieur à 0 ; rouge si total nul ; rouge si l'appel Apex échoue. |

La couverture atteint 100 % sur les 6 classes et triggers applicatifs, pour 75 % exigés.

### Les scripts de mesure (`scripts/`)

| Script | Rôle |
|---|---|
| `apex/measure-order-processing.apex` | Crée N commandes, ajoute les lignes, active, mesure les requêtes, DML et CPU, vérifie les résultats, puis annule tout. Lancé avant et après les corrections. |
| `apex/seed-performance-data.apex` | Crée 500 comptes, dont 100 avec 5 commandes activées, pour mesurer le batch. Ces données restent dans l'org. |
| `apex/measure-revenue-chunk.apex` | Compare, sur 50 comptes, l'ancien schéma (une requête par compte) au service actuel. |
| `performance/PerformanceBaselineBatch.cls.txt` | Copie du batch « naïf » de référence, déployé temporairement pour la comparaison puis supprimé de l'org. |

## 8. Les chiffres clés à retenir

| Mesure | Avant | Après |
|---|---|---|
| 150 commandes activées en une fois | Plantage : `Too many SOQL queries: 101` | OK, 1 requête |
| `NetAmount__c` correct (10 commandes) | 1 / 10 | 10 / 10 |
| Chiffre d'affaires (attendu 1 000) | 2 000, compté deux fois | 1 000 |
| Activation de 40 commandes | 40 SOQL, 262 ms CPU | 1 SOQL, 71 ms CPU |
| Batch, 500 comptes | 10 lots, 22,3 s en moyenne | 1 lot, 3 s en moyenne |
| Lot de 50 comptes | 50 SOQL, 50 DML, 368 ms | 1 SOQL, 1 DML, 78 ms |

Ce qu'il faut savoir dire sur ces chiffres :
- Les **durées** et le **CPU** varient d'une exécution à l'autre. Les nombres de **requêtes** et de **DML** sont fiables.
- **Efficacité énergétique** : Salesforce ne la mesure pas. On utilise des indicateurs indirects (moins de CPU, de requêtes, d'écritures et de lots, donc moins de charge serveur), sans chiffre en kWh.
- Pour la « mise à jour hebdomadaire qui prend des heures », la vraie optimisation est **de ne plus recalculer le chiffre d'affaires chaque semaine**. Il ne dépend pas des prix produits, et le trigger le maintient à jour au fil de l'eau.

## 9. Ce qu'il reste à faire

### Étape 5 — Pipeline CI/CD
1. Créer **ton** dépôt GitHub et y pousser les branches `main` et `dev`. Le dépôt actuel est un clone d'OpenClassrooms, avec un remote nommé `upstream`.
2. Créer une **connexion sécurisée** entre GitHub et l'org : un secret GitHub contenant l'« auth URL » de l'org (`sf org display --verbose`), jamais dans le code.
3. Écrire `.github/workflows/deploy.yml` :
   - authentification à l'org ;
   - calcul du delta avec `sfdx-git-delta` ;
   - sur une pull request : validation sans déploiement, avec tests ;
   - sur `main` : déploiement avec `--test-level RunLocalTests` ;
   - lancement des tests Jest du LWC.
4. Tester le pipeline : une pull request `dev` → `main` doit passer, puis déployer.
5. Respecter le flux de la note : branche de fonctionnalité → `dev` → `main`.

La grille demande que le pipeline « prenne en compte les environnements de test et de production ». La note n'impose qu'une seule org : on peut présenter la validation sur pull request comme l'environnement de test et le déploiement sur `main` comme la production, et l'expliquer dans la documentation.

### Étape 6 — Documentation et PDF
1. **Captures d'écran** :
   - le LWC sur une page Compte, avec un bandeau vert et un bandeau rouge (le composant n'a **pas encore** été vérifié dans l'org) ;
   - les résultats des tests et de la couverture dans la Developer Console ou le Setup ;
   - un import Data Loader réel (pas encore fait : seule une simulation Apex l'a été) ;
   - le pipeline GitHub Actions au vert.
2. **Rapport de tests** : tableau succès/échec, fréquence d'exécution (à chaque pull request et chaque déploiement), types de tests (unitaires Apex, unitaires Jest, tests de volume) et pourquoi.
3. **Rapport de performance** : reprendre `docs/04-performance.md`, justifier les outils choisis (`Limits`, `AsyncApexJob`, logs) et expliquer pourquoi Performance Analyzer n'a pas été utilisé.
4. **Documentation technique** : corrections, refactorisation, pipeline, bonnes pratiques de maintenance.
5. Remplir la fiche d'autoévaluation et le Journal de l'IA proposé par OpenClassrooms : ce projet a été réalisé avec l'aide d'une IA.

### Points de vigilance pour la soutenance
- Savoir expliquer **pourquoi** chaque bug se produisait, en particulier les governor limits et `trigger.new[0]`.
- Savoir justifier `without sharing` sur `AccountRevenueService` et `with sharing` sur le contrôleur.
- Savoir expliquer pourquoi l'ancien code a dû être **supprimé** explicitement de l'org : un déploiement ne supprime rien par défaut.
- **Limite du batch :** il ne retraite pas un compte qui n'a plus aucune commande activée.
- Les violations PMD restantes sont volontaires et justifiées dans `docs/03-refactorisation.md`.

## 10. Organisation Git

| Branche | Contenu |
|---|---|
| `main` | Code d'origine d'OpenClassrooms, sans modification. Ne reçoit le travail qu'en fin de parcours, via le pipeline. |
| `dev` | Toutes les étapes 1 à 4 fusionnées. |
| `feature/fix-critical-bugs` | Étape 2. |
| `feature/refactor-order-logic` | Étape 3. |
| `feature/optimize-revenue-batch` | Étape 4. |

Org Salesforce utilisée : Developer Edition, alias CLI `P9`.
