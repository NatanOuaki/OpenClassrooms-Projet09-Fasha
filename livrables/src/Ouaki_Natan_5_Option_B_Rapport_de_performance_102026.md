# Rapport de performance

<div class="meta">Projet 9 — Optimisation de l'application Salesforce de Fasha · Natan Ouaki · novembre 2026<br>
Org de mesure : Salesforce Developer Edition · Scripts : dossier <code>scripts/</code> du dépôt</div>

## 1. Objectif

Les commerciaux de Fasha subissent des erreurs et des lenteurs à la mise à jour des commandes, et le traitement hebdomadaire de mise à jour du chiffre d'affaires dure plusieurs heures. L'objectif est de mesurer ces problèmes, de les corriger et de **prouver le gain avec des mesures avant / après**.

## 2. Outils de mesure et justification

| Outil | Utilisation | Pourquoi |
|---|---|---|
| Classe `Limits` (Apex) | Nombre de requêtes SOQL, d'opérations DML et temps CPU consommés par un traitement | Ce sont exactement les **governor limits** qui faisaient planter l'application ; les compteurs SOQL et DML sont déterministes, donc comparables d'une exécution à l'autre |
| `AsyncApexJob` | Statut, nombre de lots, erreurs et durée des jobs batch | Mesure le traitement de masse dans ses conditions réelles (asynchrone) |
| Journaux de débogage (`sf apex run`) | Lecture des mesures écrites par `System.debug` | Trace écrite et reproductible de chaque mesure |
| Tâche de chargement en masse (Configuration) | Durée et lots d'un import API Bulk | Reproduit le cas Data Loader de la note de cadrage |

**Performance Analyzer** n'a pas été utilisé : il analyse la vitesse de chargement des pages Lightning, alors que les problèmes de Fasha se situent côté serveur (triggers et batch). Les compteurs `Limits` mesurent directement la cause des erreurs.

Les scripts sont versionnés dans le dépôt et **exécutés à l'identique avant et après** la correction :

- `scripts/apex/measure-order-processing.apex` : crée N commandes, ajoute leurs lignes, les active, mesure, vérifie les résultats, puis annule tout (rollback) ;
- `scripts/apex/seed-performance-data.apex` : jeu de données de 500 comptes, dont 100 avec 5 commandes activées ;
- `scripts/apex/measure-revenue-chunk.apex` : un lot de 50 comptes, ancien schéma comparé au nouveau service.

## 3. Goulets d'étranglement identifiés

| Goulet | Code d'origine | Effet |
|---|---|---|
| Requête SOQL et `update` **dans une boucle** | `UpdateAccountCA.trigger` | 1 requête et 1 écriture par commande : plantage au-delà de 100 commandes par transaction |
| Traitement du seul premier enregistrement | `CalculMontant.trigger` (`trigger.new[0]`) | Données fausses dès qu'un import contient plusieurs commandes |
| Recalcul à chaque modification | `UpdateAccountCA.trigger` | Chiffre d'affaires compté plusieurs fois, écritures inutiles |
| Batch sur **tous** les comptes | `UpdateAllAccounts.cls` | Traite aussi les comptes sans commande |
| Recalcul hebdomadaire du chiffre d'affaires | Processus de Fasha | Traitement de plusieurs heures **sans effet** : un changement de prix produit ne modifie pas les commandes déjà validées |

## 4. Solutions appliquées

1. **Bulkification** : les identifiants sont collectés dans un `Set`, puis **une** requête agrégée (`SUM ... GROUP BY AccountId`) et **une** mise à jour traitent tout le lot.
2. **Filtrage** : le chiffre d'affaires n'est recalculé que pour les comptes dont une commande passe au statut `Activated`, ou le quitte.
3. **Batch ciblé** : `AccountRevenueBatch` ne sélectionne que les comptes qui ont au moins une commande activée (semi-jointure SOQL).
4. **Suppression du recalcul hebdomadaire** : le chiffre d'affaires est tenu à jour par le trigger ; le batch est réservé aux migrations de données. La mise à jour hebdomadaire des prix ne touche que les fiches produits.

## 5. Résultats avant / après

### 5.1 Activation des commandes (trigger)

| Commandes | Avant : SOQL / DML / CPU | Après : SOQL / DML / CPU | Gain SOQL |
|---|---|---|---|
| 10 | 10 / 11 / 82 ms | 1 / 2 / 31 ms | -90 % |
| 40 | 40 / 41 / 262 ms | 1 / 2 / 71 ms | -98 % |
| 150 | **Échec : `Too many SOQL queries: 101`** | 1 / 2 / 176 ms | Le traitement aboutit |
| 200 | Non mesuré (échec dès 101) | 1 / 2 / 277 ms | — |

Le nombre de requêtes ne dépend plus du volume : il reste à **1**, quel que soit le nombre de commandes.

### 5.2 Ajout des lignes de commande (calcul de `NetAmount__c`)

| Lignes | Avant : SOQL / DML / CPU | Après : SOQL / DML / CPU |
|---|---|---|
| 10 | 10 / 11 / 111 ms | 0 / 1 / 39 ms |
| 40 | 40 / 41 / 313 ms | 0 / 1 / 77 ms |
| 150 | Échec | 0 / 1 / 195 ms |
| 200 | Non mesuré | 0 / 1 / 262 ms |

### 5.3 Exactitude des résultats

| Commandes | Avant : `NetAmount__c` correct | Avant : CA obtenu / attendu | Après : `NetAmount__c` correct | Après : CA obtenu / attendu |
|---|---|---|---|---|
| 10 | 1 / 10 | 2 000 / 1 000 | 10 / 10 | 1 000 / 1 000 |
| 40 | 1 / 40 | 8 000 / 4 000 | 40 / 40 | 4 000 / 4 000 |
| 250, import API Bulk | — | — | 250 / 250 | — |

### 5.4 Batch de recalcul du chiffre d'affaires (500 comptes, 3 exécutions)

La version de référence reproduit le schéma d'origine : tous les comptes, une requête et une écriture par compte, lots de 50 pour rester sous la limite de 100 requêtes. Le batch d'origine ne calculait rien : sa durée n'aurait pas été comparable.

| Mesure | Référence | Batch ciblé | Gain |
|---|---|---|---|
| Comptes traités | 500 | 100 | -80 % |
| Lots (chunks) | 10 | 1 | -90 % |
| Durées mesurées (s) | 21 / 17 / 29 | 4 / 4 / 1 | — |
| **Durée moyenne** | **22,3 s** | **3 s** | **-87 %** |
| Erreurs | 0 | 0 | — |
| Chiffre d'affaires total | 50 000 | 50 000 | Identique |

### 5.5 Un lot de 50 comptes

| Mesure | Une requête par compte | `AccountRevenueService` | Gain |
|---|---|---|---|
| Requêtes SOQL | 50 | 1 | -98 % |
| Opérations DML | 50 | 1 | -98 % |
| Temps CPU | 368 ms | 78 ms | -79 % |

## 6. Efficacité énergétique

Salesforce est une plateforme mutualisée : elle ne fournit aucune mesure de consommation électrique par traitement. L'efficacité énergétique est donc évaluée par des **indicateurs indirects** de charge serveur, chacun correspondant à du travail machine évité :

| Indicateur indirect | Évolution | Effet |
|---|---|---|
| Temps CPU | -62 % à -79 % selon le scénario | Moins de calcul serveur |
| Requêtes SOQL | -90 % à -98 % | Moins d'accès à la base de données |
| Opérations DML | -98 % | Moins d'écritures et de journalisation |
| Lots asynchrones | -90 % | Moins de jobs planifiés et exécutés |
| Recalcul hebdomadaire | Supprimé | Le traitement le plus lourd n'est plus exécuté inutilement |

Ces indicateurs montrent une baisse nette de la charge. En revanche, aucun chiffre en kWh ou en CO₂ ne peut être calculé de façon fiable sur cette plateforme.

## 7. Limites de la mesure

- Les volumes mesurés (jusqu'à 500 comptes et 250 lignes importées) sont inférieurs à ceux de Fasha : la durée de « plusieurs heures » n'a pas été reproduite.
- L'org Developer Edition partage ses ressources : les durées et le CPU varient d'une exécution à l'autre ; les compteurs SOQL et DML sont, eux, stables.
- Le gain de 80 % sur le nombre de comptes traités dépend de la proportion de comptes ayant des commandes activées (20 % dans ce jeu de données).
- Un compte qui n'a plus aucune commande activée n'est pas retraité par le batch ; son chiffre d'affaires est remis à zéro par le trigger lors du changement de statut.

## 8. Conclusion

Les deux erreurs bloquantes ont disparu : dépassement de limite et `NetAmount__c` faux à l'import. La consommation ne dépend plus du volume : **1 requête au lieu de N**. Le recalcul du chiffre d'affaires est **7 fois plus rapide** en moyenne sur le jeu de test, et le recalcul hebdomadaire, inutile, est supprimé.
