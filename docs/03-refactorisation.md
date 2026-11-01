# Étape 3 — Refactorisation

## Nouvelle structure

```
OrderTrigger (un seul trigger sur Order)
  └─ OrderTriggerHandler (aiguillage des événements)
       ├─ OrderService (NetAmount__c, détection d'activation)
       └─ AccountRevenueService (chiffre d'affaires, réutilisable par le batch)
AccountOrdersController → LWC accountOrdersTotal
AccountRevenueBatch (logique ajoutée à l'étape 4)
```

## Renommages (conventions de nommage Java)

Classes en PascalCase, méthodes et variables en camelCase, constantes en UPPER_SNAKE_CASE, noms anglais explicites.

| Ancien nom | Nouveau nom |
|---|---|
| `CalculMontant.trigger` + `UpdateAccountCA.trigger` | `OrderTrigger.trigger` |
| `MyTeamOrdersController` | `AccountOrdersController` |
| `getSumOrdersByAccount` | `getActivatedOrdersTotal` |
| `UpdateAllAccounts` | `AccountRevenueBatch` |
| `testUpdateAllAccounts` | `AccountRevenueBatchTest` |
| `CalculMontantTest` | `OrderServiceTest` |
| `UpdateAccountCATest` | `OrderTriggerHandlerTest` |
| `MyTeamOrdersControllerTest` | `AccountOrdersControllerTest` |
| LWC `orders` | LWC `accountOrdersTotal` |

Les champs `Chiffre_d_affaire__c`, `NetAmount__c` et `ShipmentCost__c` gardent leur nom d'API : les renommer casserait les données et intégrations existantes, et ce sont les noms utilisés par la note de cadrage.

## Choix techniques

- **Un trigger par objet** : l'ordre d'exécution ne dépend plus de Salesforce.
- **`AccountRevenueService` en `without sharing`** : le chiffre d'affaires doit inclure toutes les commandes du compte, même celles que l'utilisateur ne voit pas. C'était déjà le comportement de l'ancien trigger, qui s'exécutait en mode système.
- **`AccountOrdersController` en `with sharing` et `WITH USER_MODE`** : le LWC respecte les droits de l'utilisateur connecté.
- **`global` retiré du batch** : aucun package géré ne l'exige.

## Contrôles

| Outil | Résultat |
|---|---|
| Tests Apex (`RunLocalTests`) | 13 / 13, 100 % de couverture sur les 6 classes et triggers applicatifs |
| Tests Jest | 3 / 3 |
| ESLint (LWC) | 0 erreur |
| Salesforce Code Analyzer (PMD) | 0 violation de sévérité haute après correction |
| Script de mesure, 200 commandes | Résultats identiques à l'étape 2 |

Violations modérées conservées volontairement :

- `AvoidLogicInTrigger` : le trigger ne fait qu'aiguiller vers le handler.
- `AvoidBooleanMethodParameters` et `ExcessiveParameterList` sur `TestDataFactory` : paramètre `doInsert` courant dans une classe de test.
- `EmptyStatementBlock` sur `AccountRevenueBatch` : `execute` sera rempli à l'étape 4 ; `finish` est imposé par l'interface et reste vide.

## Déploiement

Un déploiement par `--source-dir` ne supprime rien : l'ancien code a été retiré de l'org avec `--post-destructive-changes`. Sans cela, les anciens triggers auraient continué de s'exécuter en plus d'`OrderTrigger`.
