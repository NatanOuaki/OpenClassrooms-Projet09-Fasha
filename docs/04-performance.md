# Étape 4 — Optimisation de la performance

## Constat

La note de cadrage indique que le traitement hebdomadaire de mise à jour du chiffre d'affaires prend plusieurs heures, alors que la mise à jour des prix ne concerne que les fiches produits. Le dépôt ne contient aucune planification de ce traitement : seule la classe de batch est disponible.

Le chiffre d'affaires ne dépend pas du prix courant des produits : il additionne `TotalAmount`, calculé à partir du prix figé sur chaque ligne de commande. Un changement de prix ne le modifie donc pas (test `shouldIgnoreProductPriceChanges`).

## Solutions appliquées

1. **Ne plus recalculer le chiffre d'affaires chaque semaine** : `AccountRevenueBatch` se lance à la demande, lors d'une migration. La règle métier évite ce traitement inutile. Le trigger maintient le chiffre d'affaires au fil de l'eau.
2. **Ciblage SOQL** : le `start` ne retient que les comptes ayant une commande `Activated`.
3. **Traitement groupé** : une requête agrégée et une mise à jour par lot, au lieu d'une par compte.

Limite à connaître : un compte qui n'a plus aucune commande `Activated` n'est pas retraité par le batch. Son chiffre d'affaires est remis à zéro par le trigger lors du changement de statut.

## Méthode

- **Org** : Developer Edition, 500 comptes, dont 100 avec 5 commandes activées (`scripts/apex/seed-performance-data.apex`).
- **Version de référence** : `PerformanceBaselineBatch` (copie dans `scripts/performance/`), déployée temporairement puis supprimée. Elle reprend le schéma d'origine : tous les comptes, une requête et une mise à jour par compte, lots de 50 pour rester sous la limite de 100 requêtes. Le batch d'origine ne calculant rien, sa durée n'aurait pas été comparable.
- **Durée** : `CompletedDate - CreatedDate` de `AsyncApexJob`, précision à la seconde, attente en file comprise.
- **Consommation** : `Limits` dans `scripts/apex/measure-revenue-chunk.apex`, une exécution.

## Résultats

### Jobs batch complets (3 exécutions)

| Mesure | Référence | Batch ciblé | Gain |
|---|---|---|---|
| Comptes traités | 500 | 100 | -80 % |
| Lots (chunks) | 10 | 1 | -90 % |
| Durées (s) | 21 / 17 / 29 | 4 / 4 / 1 | |
| Durée moyenne (s) | 22,3 | 3 | -87 % |
| Erreurs | 0 | 0 | |
| Chiffre d'affaires total | 50 000 | 50 000 | Identique |

### Lot de 50 comptes

| Mesure | Une requête par compte | `AccountRevenueService` | Gain |
|---|---|---|---|
| Requêtes SOQL | 50 | 1 | -98 % |
| DML | 50 | 1 | -98 % |
| CPU | 368 ms | 78 ms | -79 % |

### Efficacité énergétique

Salesforce ne fournit aucune mesure d'énergie par traitement. Les indicateurs retenus sont donc indirects : temps CPU, nombre de requêtes, d'écritures et de lots. Tous baissent, ce qui réduit la charge serveur, sans qu'une économie en kWh ou en CO₂ puisse être chiffrée ici.

## Limites

- Le volume mesuré est bien inférieur à celui de Fasha : la durée de « plusieurs heures » n'a pas été reproduite.
- Une org Developer Edition partage ses ressources : les durées varient d'une exécution à l'autre.
- Le gain de 80 % sur les comptes dépend de ce jeu de données, où 20 % des comptes ont des commandes activées.
- Les mesures viennent de `Limits` et de `AsyncApexJob`. Performance Analyzer n'a pas été utilisé.

## Lancement du batch

```apex
Database.executeBatch(new AccountRevenueBatch(), AccountRevenueBatch.DEFAULT_CHUNK_SIZE);
```
