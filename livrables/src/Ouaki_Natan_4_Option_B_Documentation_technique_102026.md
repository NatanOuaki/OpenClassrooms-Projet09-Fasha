# Documentation technique

<div class="meta">Projet 9 — Optimisation de l'application Salesforce de Fasha · Natan Ouaki · octobre–novembre 2026<br>
Dépôt : <a href="https://github.com/NatanOuaki/OpenClassrooms-Projet09-Fasha">github.com/NatanOuaki/OpenClassrooms-Projet09-Fasha</a></div>

## 1. Contexte

Fasha, distributeur de vêtements, gère ses comptes et ses commandes dans Salesforce. L'application présentait des erreurs bloquantes, des montants faux, un code désorganisé et aucun déploiement automatisé. Ce document décrit les corrections, la refactorisation, les tests et le pipeline CI/CD.

```
Account ── Chiffre_d_affaire__c  (somme des commandes activées)
  └── Order ── TotalAmount, ShipmentCost__c, NetAmount__c, Status
        └── OrderItem ── UnitPrice × Quantity (prix figé à la saisie)
```

Le prix est copié sur la ligne de commande : une mise à jour des prix produits ne modifie jamais le chiffre d'affaires des commandes validées.

## 2. Anomalies et corrections

| # | Anomalie | Cause dans le code | Correction |
|---|---|---|---|
| 1 | Erreur au-delà de 100 commandes | `UpdateAccountCA` : SOQL et `update` **dans la boucle** → `Too many SOQL queries: 101` | Identifiants dans un `Set`, une requête agrégée, une mise à jour par lot |
| 2 | Chiffre d'affaires faux | Montant ajouté à chaque modification, sans filtre de statut → double comptage | Recalcul de la somme des commandes `Activated`, au seul changement de statut |
| 3 | `NetAmount__c` faux avec Data Loader | `CalculMontant` ne lisait que `trigger.new[0]` | Boucle sur tous les enregistrements ; valeurs vides traitées comme 0 |
| 4 | Montant affiché faux | Le contrôleur additionnait toutes les commandes de l'org | Filtre par compte et statut, `with sharing`, `WITH USER_MODE` |
| 5 | Affichage incorrect du LWC | Aucun appel Apex, deux bandeaux affichés en même temps | `@wire`, `lwc:if` / `lwc:else`, cible page Compte |
| 6 | Traitement de masse inutile | Batch sur tous les comptes, `execute` vide | Batch ciblé réutilisant le service de calcul |
| 7 | Tests sans valeur | Aucune assertion, données invalides | `TestDataFactory` et 14 tests avec assertions |
| 8 | Aucun déploiement automatique | Workflow sans extension `.yml`, étapes vides | Pipeline GitHub Actions complet |

Chaque bug a été **reproduit avant correction** par un script (`scripts/apex/`), puis vérifié avec le même script après correction.

## 3. Refactorisation

```
OrderTrigger  (un seul trigger sur Order : before update, after update)
  └── OrderTriggerHandler           aiguillage des événements
        ├── OrderService            NetAmount__c, détection d'activation
        └── AccountRevenueService   chiffre d'affaires (requête agrégée)
AccountRevenueBatch ──────────────► AccountRevenueService
AccountOrdersController ◄── LWC accountOrdersTotal (page Compte)
```

- **Un trigger par objet** : l'ordre d'exécution est maîtrisé. `NetAmount__c` est calculé avant la sauvegarde, sans DML supplémentaire ; le chiffre d'affaires après.
- **Un seul service de calcul**, partagé par le trigger et le batch : pas de logique dupliquée.
- **Conventions Java** : classes en PascalCase, méthodes et variables en camelCase, constantes en UPPER_SNAKE_CASE (`STATUS_ACTIVATED`), noms anglais explicites, classes de test suffixées `Test`.

| Avant | Après |
|---|---|
| `CalculMontant` + `UpdateAccountCA` | `OrderTrigger` + `OrderTriggerHandler` + `OrderService` |
| `MyTeamOrdersController.getSumOrdersByAccount` | `AccountOrdersController.getActivatedOrdersTotal` |
| `UpdateAllAccounts` / `testUpdateAllAccounts` | `AccountRevenueBatch` / `AccountRevenueBatchTest` |
| LWC `orders` | LWC `accountOrdersTotal` |

Les noms d'API des champs sont conservés : les renommer casserait les données et les intégrations existantes.

**Sécurité.** `AccountOrdersController` est en `with sharing` avec `WITH USER_MODE` : le composant n'affiche que ce que l'utilisateur a le droit de voir. `AccountRevenueService` est en `without sharing`, justifié en commentaire : le chiffre d'affaires doit inclure toutes les commandes du compte, quel que soit l'utilisateur qui déclenche le calcul. La classe ne renvoie aucune donnée à l'interface.

**Qualité.** ESLint : 0 erreur. Salesforce Code Analyzer (PMD) : 0 violation de sévérité haute.

## 4. Tests

| Type | Contenu | Résultat |
|---|---|---|
| Unitaires et intégration Apex | Règles métier, passage réel par le trigger | 14 / 14, couverture de l'org **100 %** |
| Volume | 150 et 200 commandes en une transaction | Plus d'erreur de limite |
| Jest (LWC) | Bandeau vert, rouge, erreur Apex | 3 / 3, couverture 100 % |
| Import API Bulk (Data Loader) | 250 lignes en 2 lots | 250 / 250 corrects |

Le détail figure dans le rapport de tests (livrable 1), les mesures dans le rapport de performance (livrable 5).

## 5. Pipeline CI/CD

### 5.1 Flux

```
feature/xxx ──PR──► dev ──PR──► main ──push──► déploiement Salesforce
                 validation   validation      RunLocalTests + déploiement
```

| Événement | Environnement GitHub | Action Salesforce |
|---|---|---|
| Pull request vers `dev` ou `main` | `test` | `sf project deploy validate` : simulation complète avec tests, rien n'est gardé |
| Push sur `main` | `production` | `sf project deploy start` : déploiement réel avec tests |

### 5.2 Étapes de `.github/workflows/salesforce-ci-cd.yml`

| Étape | Commande | Rôle |
|---|---|---|
| Qualité LWC | `npm ci`, `eslint`, `sfdx-lwc-jest --coverage` | Bloque avant tout appel à Salesforce |
| Outils | `@salesforce/cli`, `sfdx-git-delta` | Node 22 |
| Authentification | `sf org login sfdx-url` | Secret chiffré `SFDX_AUTH_URL`, jamais dans le code |
| Delta | `sf sgd source delta --from <base> --to HEAD` | Génère `package.xml` (à déployer) et `destructiveChanges.xml` (à supprimer) |
| Validation / déploiement | `--manifest`, `--post-destructive-changes`, `--test-level RunLocalTests` | Refusé si un seul test échoue |

Le **`package.xml`** liste, par type (`ApexClass`, `ApexTrigger`, `LightningComponentBundle`…), les composants modifiés depuis la branche de base. Le **`destructiveChanges.xml`** liste ceux supprimés du dépôt : sans lui, les anciens triggers seraient restés actifs dans l'org.

### 5.3 Authentification

Le secret `SFDX_AUTH_URL` (format `force://PlatformCLI::<refresh token>@<org>`) est obtenu par `sf org login web` puis `sf org display --verbose`, et envoyé chiffré avec `gh secret set`. Dans le job, il est écrit dans un fichier temporaire, utilisé par `sf org login sfdx-url`, puis supprimé ; GitHub le masque dans les journaux. **Évolution recommandée** : utilisateur d'intégration dédié, flux JWT avec certificat, un secret par environnement et approbation obligatoire sur `production`.

### 5.4 Problèmes résolus à la mise en place

| Symptôme | Correction |
|---|---|
| Workflow fourni ignoré (pas d'extension `.yml`) | Nouveau fichier `salesforce-ci-cd.yml` |
| `markAsUncloneable is not a function` | Node 22, requis par la Salesforce CLI |
| `No directory found at .temp` | `mkdir -p .temp` avant le delta |
| Anciens triggers toujours actifs | `--post-destructive-changes` |

## 6. Bonnes pratiques de maintenance

- Jamais de SOQL ni de DML dans une boucle ; tester avec au moins 200 enregistrements.
- Ajouter toute logique dans un service appelé par le handler, pas dans le trigger.
- Créer les données de test avec `TestDataFactory`, toujours avec des assertions.
- Passer par une pull request validée par le pipeline ; ne jamais pousser directement sur `main`.
- Renouveler `SFDX_AUTH_URL` si la connexion est révoquée ou expire.
- Attribuer le permission set `Order_Revenue_Access` aux utilisateurs qui doivent voir les montants.
- Lancer `AccountRevenueBatch` uniquement après une migration de données ; pas de recalcul hebdomadaire.
