# Étape 2 — Résultats des corrections

Org de test : Developer Edition (alias `P9`). Mesures : `scripts/apex/measure-order-processing.apex`, script Apex anonyme exécuté à l'identique avant et après correction, avec `Limits.getQueries()`, `Limits.getDmlStatements()` et `Limits.getCpuTime()`. Les données sont annulées par un rollback en fin de script.

Chaque run ne comprend qu'une exécution : les temps CPU sont indicatifs. Les nombres de requêtes et de DML sont, eux, déterministes.

## Comportement fonctionnel

| Commandes | Avant : `NetAmount__c` correct | Avant : CA obtenu / attendu | Après : `NetAmount__c` correct | Après : CA obtenu / attendu |
|---|---|---|---|---|
| 10 | 1 / 10 | 2 000 / 1 000 | 10 / 10 | 1 000 / 1 000 |
| 40 | 1 / 40 | 8 000 / 4 000 | 40 / 40 | 4 000 / 4 000 |
| 150 | Échec `Too many SOQL queries: 101` | Échec | 150 / 150 | 15 000 / 15 000 |
| 200 | Non mesuré | Non mesuré | 200 / 200 | 20 000 / 20 000 |

## Consommation (activation des commandes)

| Commandes | Avant : SOQL / DML / CPU | Après : SOQL / DML / CPU |
|---|---|---|
| 10 | 10 / 11 / 82 ms | 1 / 2 / 31 ms |
| 40 | 40 / 41 / 262 ms | 1 / 2 / 71 ms |
| 150 | Échec | 1 / 2 / 176 ms |
| 200 | Non mesuré | 1 / 2 / 277 ms |

## Consommation (ajout des lignes de commande)

| Lignes | Avant : SOQL / DML / CPU | Après : SOQL / DML / CPU |
|---|---|---|
| 10 | 10 / 11 / 111 ms | 0 / 1 / 39 ms |
| 40 | 40 / 41 / 313 ms | 0 / 1 / 77 ms |
| 150 | Échec | 0 / 1 / 195 ms |
| 200 | Non mesuré | 0 / 1 / 262 ms |

Le DML de l'activation inclut la mise à jour des commandes par le script lui-même.

## Tests

| Suite | Résultat |
|---|---|
| Apex (`RunLocalTests`) | 10 / 10 |
| Jest (LWC) | 3 / 3 |

| Composant Apex | Lignes couvertes |
|---|---|
| `UpdateAccountCA` | 17 / 17 |
| `CalculMontant` | 4 / 4 |
| `MyTeamOrdersController` | 5 / 5 |
| `UpdateAllAccounts` | 5 / 5 |

## Point découvert pendant les tests

Dans une org neuve, les champs personnalisés ne sont accessibles à aucun utilisateur. Le permission set `Order_Revenue_Access` a été ajouté au projet : il doit être attribué aux utilisateurs concernés.

## Reste à vérifier

- Le LWC n'a été testé qu'avec Jest : il reste à le placer sur la page Compte et à contrôler les deux bandeaux.
- Le volume Data Loader est simulé par des insertions groupées en Apex : un import réel reste à faire pour le rapport.
- `UpdateAllAccounts` ne fait encore aucun calcul : il sera traité à l'étape 4.
