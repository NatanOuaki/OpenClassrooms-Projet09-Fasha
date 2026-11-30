# Rapport de tests et de couverture de code

<div class="meta">Projet 9 — Optimisation de l'application Salesforce de Fasha · Natan Ouaki · novembre 2026<br>
Org de test : Salesforce Developer Edition · Dépôt : <a href="https://github.com/NatanOuaki/OpenClassrooms-Projet09-Fasha">github.com/NatanOuaki/OpenClassrooms-Projet09-Fasha</a></div>

## 1. Synthèse

| Indicateur | Résultat | Exigence |
|---|---|---|
| Tests Apex | **14 / 14 réussis** | Tous réussis |
| Couverture de code Apex de l'organisation | **100 %** | ≥ 75 % |
| Tests Jest du composant LWC | **3 / 3 réussis** | — |
| Couverture Jest du composant LWC | **100 %** (lignes, branches, fonctions) | — |
| Import en masse réel (API Bulk, 250 lignes) | **250 / 250 sans erreur, `NetAmount__c` correct sur 250 commandes** | — |
| Tests en échec restants | **0** | 0 |

## 2. Types de tests et justification

| Type | Outil | Ce qu'il couvre | Pourquoi ce choix |
|---|---|---|---|
| **Tests unitaires Apex** | `@IsTest`, `Assert`, `Test.startTest()` / `stopTest()` | Chaque règle métier : calcul de `NetAmount__c`, chiffre d'affaires à l'activation, filtre par compte et par statut | Obligatoires pour déployer (75 %) ; ils isolent chaque règle et réinitialisent les limites dans `startTest()` |
| **Tests de volume (bulk)** | Tests Apex avec 150 et 200 enregistrements | Les deux bugs critiques, qui n'apparaissaient qu'en volume | Les bugs d'origine (`trigger.new[0]`, requêtes dans la boucle) ne se voient pas avec un seul enregistrement |
| **Tests d'intégration** | Tests Apex qui passent par le trigger (`insert` / `update` réels) | Chaîne trigger → handler → services → base | Vérifient que les composants fonctionnent ensemble, et pas seulement isolément |
| **Tests unitaires LWC** | Jest (`@salesforce/sfdx-lwc-jest`), adaptateur `@wire` simulé | Affichage du bandeau vert ou rouge, cas d'erreur Apex | Rapides, sans org ; ils testent l'interface indépendamment d'Apex |
| **Test manuel / recette** | Org Developer Edition, page Compte, API Bulk | Comportement réel pour l'utilisateur et import de masse | Confirme le résultat dans les conditions de Fasha (Data Loader) |

Toutes les données de test sont créées par la classe **`TestDataFactory`**, réutilisable par toutes les classes de test : comptes, produit et prix catalogue, commandes, lignes, activation.

## 3. Résultats des tests Apex

Exécution : `sf apex run test --test-level RunLocalTests --code-coverage` sur l'org de test.

| Classe de test | Méthode | Scénario vérifié | Résultat | Durée |
|---|---|---|---|---|
| OrderServiceTest | shouldComputeNetAmountForSingleOrder | `NetAmount__c` = 1 000 − 50 = 950 | Réussi | 305 ms |
| OrderServiceTest | shouldComputeNetAmountForEveryOrderInBulk | **200 commandes** en une transaction, toutes calculées (cas Data Loader) | Réussi | 2 336 ms |
| OrderServiceTest | shouldHandleMissingShipmentCost | Frais de livraison vides traités comme 0 | Réussi | 320 ms |
| OrderTriggerHandlerTest | shouldUpdateRevenueWhenOrderIsActivated | Chiffre d'affaires mis à jour à l'activation | Réussi | 1 455 ms |
| OrderTriggerHandlerTest | shouldNotChangeRevenueForDraftOrders | Un brouillon ne compte pas | Réussi | 279 ms |
| OrderTriggerHandlerTest | shouldNotCountActivatedOrderTwiceOnLaterUpdate | Pas de double comptage après une modification | Réussi | 416 ms |
| OrderTriggerHandlerTest | shouldHandleAccountWithMoreThan100Orders | **150 commandes** activées sans dépasser les limites | Réussi | 4 355 ms |
| AccountRevenueServiceTest | shouldDoNothingWithoutAccounts | Aucun DML si aucun compte | Réussi | 38 ms |
| AccountRevenueServiceTest | shouldResetRevenueWhenAccountHasNoActivatedOrder | Remise à 0 sans commande activée | Réussi | 254 ms |
| AccountRevenueServiceTest | shouldIgnoreProductPriceChanges | Un changement de prix produit ne modifie pas le CA | Réussi | 743 ms |
| AccountRevenueBatchTest | shouldRecomputeRevenueOfAccountsWithActivatedOrders | Le batch corrige un CA erroné | Réussi | 879 ms |
| AccountRevenueBatchTest | shouldSkipAccountsWithoutActivatedOrder | Aucun lot pour les comptes sans commande activée | Réussi | 570 ms |
| AccountOrdersControllerTest | shouldReturnSumOfActivatedOrdersOfAccountOnly | Seules les commandes activées du compte demandé | Réussi | 926 ms |
| AccountOrdersControllerTest | shouldReturnZeroWhenAccountHasNoOrder | Renvoie 0 sans commande | Réussi | 64 ms |

**Total : 14 réussis, 0 échec**, durée d'exécution 12,9 s.

<figure><img src="docs/screenshots/04-resultats-tests-apex.jpg"><figcaption>Historique des exécutions de tests dans l'org (Configuration › Exécution des tests d'application).</figcaption></figure>

## 4. Couverture de code

| Composant | Lignes couvertes | Couverture |
|---|---|---|
| OrderTrigger | 3 / 3 | 100 % |
| OrderTriggerHandler | 5 / 5 | 100 % |
| OrderService | 13 / 13 | 100 % |
| AccountRevenueService | 12 / 12 | 100 % |
| AccountRevenueBatch | 7 / 7 | 100 % |
| AccountOrdersController | 5 / 5 | 100 % |
| **Organisation** | **45 / 45** | **100 %** |

<figure><img src="docs/screenshots/05-couverture-code-100.jpg"><figcaption>Couverture de code globale de l'organisation : 100 % (Configuration › Classes Apex).</figcaption></figure>

### Composant LWC (Jest)

| Test | Résultat |
|---|---|
| Affiche le total quand le compte a des commandes | Réussi |
| Affiche l'erreur quand le total est 0 | Réussi |
| Affiche l'erreur quand l'appel Apex échoue | Réussi |

Couverture `accountOrdersTotal.js` : 100 % des instructions, branches, fonctions et lignes.

## 5. Recette manuelle dans l'org

### Composant sur la page Compte

<figure><img src="docs/screenshots/01-lwc-total-commandes.jpg"><figcaption>Compte avec 5 commandes activées de 100 : bandeau « Total des Commandes : 500 ».</figcaption></figure>

<figure><img src="docs/screenshots/02-lwc-erreur-sans-commande.jpg"><figcaption>Compte sans commande activée : message d'erreur attendu par la note de cadrage.</figcaption></figure>

### Import en masse (équivalent Data Loader)

250 lignes de commande importées via l'**API Bulk 2.0** (`sf data import bulk`), la même API que Data Loader en mode bulk. Salesforce les a traitées en 2 lots de déclencheurs (200 + 50).

| Mesure | Résultat |
|---|---|
| Lignes traitées | 250 |
| Lignes en échec | 0 |
| Commandes avec `NetAmount__c` correct (2 × 50 − 15 = 85) | **250 / 250** |
| Code d'origine dans le même scénario (10 commandes) | 1 / 10 correcte |

<figure><img src="docs/screenshots/03-import-bulk-250-lignes.jpg"><figcaption>Tâche de chargement en masse terminée : 2 lots, aucune erreur.</figcaption></figure>

## 6. Tests en échec corrigés

| Test / problème | Cause | Correction |
|---|---|---|
| `testUpdateAllAccounts` échouait à l'insertion | Commande créée sans `Status`, `EffectiveDate` ni `Pricebook2Id` | Données créées par `TestDataFactory` ; test renommé `AccountRevenueBatchTest` |
| `testUpdateAllAccounts` sans valeur | Aucune assertion | Assertions sur le chiffre d'affaires calculé et sur le nombre de lots |
| Test Jest `orders.test.js` | `expect(1).toBe(1)`, ne testait rien | 3 scénarios réels avec l'adaptateur `@wire` simulé |
| Accès aux champs dans une org neuve | Champs personnalisés sans permission | Permission set `Order_Revenue_Access` |

## 7. Fréquence d'exécution

| Quand | Tests exécutés | Où |
|---|---|---|
| À chaque pull request vers `dev` ou `main` | ESLint, Jest, puis tous les tests Apex (`RunLocalTests`) en validation | GitHub Actions |
| À chaque fusion dans `main` | ESLint, Jest, puis tous les tests Apex pendant le déploiement | GitHub Actions |
| Pendant le développement | Jest et tests Apex à chaque modification | Poste du développeur |

Un déploiement est refusé par Salesforce si un seul test Apex échoue : le code en production est donc toujours testé.
