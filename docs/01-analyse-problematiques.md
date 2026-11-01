# Étape 1 — Analyse des problématiques

Sources : note de cadrage Fasha, retours utilisateurs, code du dépôt d'origine.

## 1. Inventaire des anomalies

| # | Composant | Symptôme (retour utilisateur) | Cause racine identifiée dans le code |
|---|-----------|-------------------------------|--------------------------------------|
| B1 | `UpdateAccountCA.trigger` | Erreur lors de la mise à jour d'une commande sur un compte ayant ≥ 100 commandes ; « erreurs fréquentes lors de la mise à jour de commandes importantes » | Requête SOQL **et** `update` exécutés **dans la boucle** `for` : à partir de 101 commandes traitées dans la même transaction → `System.LimitException: Too many SOQL queries: 101` (et limite de 150 DML). |
| B2 | `UpdateAccountCA.trigger` | Chiffre d'affaires du compte faux | Le montant est ajouté à **chaque** mise à jour de la commande, quel que soit son statut → double comptage. Aucun filtre sur le passage au statut `Activated` exigé par la note. Si `Chiffre_d_affaire__c` est `null`, l'addition lève une `NullPointerException`. |
| B3 | `CalculMontant.trigger` | `NetAmount__c` « parfois incorrect ou manquant » ; avec Data Loader seule la 1ʳᵉ commande est mise à jour | Le trigger lit uniquement `trigger.new[0]` : il n'est **pas bulkifié**. Data Loader envoie les enregistrements par lots de 200 → seuls les premiers de chaque lot sont calculés. `ShipmentCost__c` `null` → `NullPointerException`. |
| B4 | `MyTeamOrdersController.cls` | Montant affiché sur le compte incorrect | `SELECT SUM(TotalAmount) FROM Order` sans filtre : somme de **toutes** les commandes de l'org, sans restriction au compte courant ni au statut `Activated`. Classe en `without sharing`, méthode non `cacheable`. |
| B5 | LWC `orders` | « Problème d'affichage du montant, messages d'erreur incorrects » | Le JS n'importe pas la méthode Apex (`fetchSumOrders` vide) → montant toujours vide. Le HTML affiche **les deux** bandeaux (erreur + succès) sans condition. `js-meta.xml` sans `targets` → composant non positionnable sur la page Compte. |
| B6 | `UpdateAllAccounts.cls` (batch) | Traitement hebdomadaire de plusieurs heures | Le `start` requête **tous** les comptes (au lieu de ceux qui ont des commandes `Activated`) et `execute` ne fait rien. |
| B7 | `testUpdateAllAccounts.cls` | — (qualité) | Aucune assertion, pas de `Test.startTest()/stopTest()`, `Order` créée sans `Status`, `EffectiveDate`, `Pricebook2Id` → le test échoue à l'insertion. Nom non conforme aux conventions. Pas de `TestDataFactory`. |
| B8 | `.github/workflows/main_deploy` | « Processus lents et manuels » | Fichier sans extension `.yml` → ignoré par GitHub Actions. Étapes d'authentification, de delta (`sfdx-git-delta`) et de déploiement vides. |
| B9 | Ensemble du code | Code désorganisé | Conventions de nommage non respectées (`testUpdateAllAccounts`, `CalculMontant`, mélange français/anglais), logique métier dans les triggers, `global` inutile. |

## 2. Dépendances entre composants

- `CalculMontant` (before update) et `UpdateAccountCA` (after update) s'exécutent sur le **même événement** de `Order` → à fusionner en **un seul trigger par objet** (`OrderTrigger`) avec un handler, pour maîtriser l'ordre d'exécution.
- Le batch `UpdateAllAccounts` et le trigger calculent **la même chose** (chiffre d'affaires d'un compte à partir de ses commandes `Activated`) → la logique doit vivre dans **une seule classe service** appelée par les deux.
- Le LWC dépend de `MyTeamOrdersController` : la correction de B4 conditionne celle de B5.
- Le pipeline (B8) exécute les tests (`RunLocalTests`) : il ne peut passer qu'une fois B7 corrigé (couverture ≥ 75 %).

## 3. Priorisation

Critères : impact sur l'utilisateur final × fréquence de l'erreur.

| Priorité | Anomalies | Justification |
|----------|-----------|---------------|
| **P1 — critique** | B1, B3 | Bloquent le processus de vente (erreur à l'enregistrement) et corrompent les données financières à chaque import Data Loader. |
| **P1 — critique** | B2 | Chiffre d'affaires faux sur les comptes → décisions commerciales basées sur des données erronées. |
| **P2 — majeur** | B4, B5 | Affichage faux sur chaque fiche compte → perte de confiance, vérifications manuelles. |
| **P2 — majeur** | B7 | Pas de filet de sécurité : sans tests fiables, impossible de déployer (couverture < 75 %). |
| **P3 — important** | B6 | Performance du traitement de masse / migration. |
| **P3 — important** | B8 | Automatisation du déploiement. |
| **P4 — qualité** | B9 | Maintenabilité, traitée pendant la refactorisation (étape 3). |

## 4. Plan d'action

1. **Étape 2** — corriger B1, B2, B3 (trigger unique bulkifié), B4, B5 ; créer `TestDataFactory` et des tests avec assertions, dont un test à 200+ commandes (volume Data Loader).
2. **Étape 3** — conventions de nommage (modèle Java), handler / service, suppression de `global`, renommage du LWC.
3. **Étape 4** — batch ciblé et mesures avant / après (logs de débogage, `Limits`).
4. **Étape 5** — workflow GitHub Actions `.yml` (auth, delta, déploiement `RunLocalTests`).
5. **Étape 6** — documentation technique et rapports PDF.
