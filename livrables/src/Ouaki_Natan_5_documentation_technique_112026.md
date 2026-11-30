# Documentation technique

<div class="meta">Projet 9 — Optimisation de l'application Salesforce de Fasha · Natan Ouaki · novembre 2026<br>
Dépôt : <a href="https://github.com/NatanOuaki/OpenClassrooms-Projet09-Fasha">github.com/NatanOuaki/OpenClassrooms-Projet09-Fasha</a> · API Salesforce 61.0</div>

## 1. Contexte et périmètre

Fasha, distributeur de vêtements, utilise Salesforce pour gérer ses comptes et ses commandes. L'application présentait des erreurs bloquantes, des montants faux, un code désorganisé et aucun déploiement automatisé. Ce document décrit les corrections, la refactorisation, les tests, les optimisations et le pipeline CI/CD mis en place.

### Modèle de données

```
Account ── Chiffre_d_affaire__c  (somme des commandes activées)
  └── Order ── TotalAmount (Salesforce), ShipmentCost__c, NetAmount__c, Status
        └── OrderItem ── UnitPrice × Quantity (prix figé à la saisie)
              └── PricebookEntry / Product2 (prix catalogue)
```

Le prix est copié sur la ligne de commande. Une mise à jour des prix produits ne modifie donc jamais le chiffre d'affaires des commandes déjà validées.

## 2. Analyse et corrections des anomalies

| # | Anomalie signalée | Cause identifiée dans le code | Correction |
|---|---|---|---|
| 1 | Erreur à la mise à jour d'une commande sur un compte de plus de 100 commandes | `UpdateAccountCA` : requête SOQL et `update` **dans la boucle** → `Too many SOQL queries: 101` | Identifiants collectés dans un `Set`, une requête agrégée et une mise à jour par lot |
| 2 | Chiffre d'affaires faux | Montant ajouté à chaque modification, quel que soit le statut → double comptage ; plantage si le champ est vide | Recalcul de la somme des commandes `Activated`, déclenché seulement au changement de statut |
| 3 | `NetAmount__c` faux avec Data Loader | `CalculMontant` lisait seulement `trigger.new[0]` | Boucle sur tous les enregistrements ; valeurs vides traitées comme 0 |
| 4 | Montant affiché faux sur le compte | `MyTeamOrdersController` additionnait toutes les commandes de l'org | Filtre par compte et par statut `Activated`, `with sharing`, `WITH USER_MODE` |
| 5 | Messages d'affichage incorrects | LWC sans appel Apex, deux bandeaux affichés en même temps, aucune cible de page | `@wire` vers Apex, `lwc:if` / `lwc:else`, cible `lightning__RecordPage` sur Account |
| 6 | Traitement de masse inutile | Batch sur tous les comptes, `execute` vide | Batch ciblé réutilisant le service de calcul |
| 7 | Tests sans valeur | Aucune assertion, données invalides | `TestDataFactory` et 14 tests avec assertions |
| 8 | Aucun déploiement automatique | Workflow sans extension `.yml`, étapes vides | Pipeline GitHub Actions complet |
| 9 | Champs invisibles dans une org neuve | Champs personnalisés sans permission | Permission set `Order_Revenue_Access` |

Chaque correction est tracée dans un commit Git dédié : `fix:`, `refactor:`, `perf:`, `ci:`, `feat:`.

## 3. Architecture après refactorisation

```
OrderTrigger  (un seul trigger sur Order : before update, after update)
  └── OrderTriggerHandler           aiguillage des événements
        ├── OrderService            NetAmount__c, détection d'activation
        └── AccountRevenueService   chiffre d'affaires (requête agrégée)
AccountRevenueBatch ──────────────► AccountRevenueService (migrations)
AccountOrdersController ◄── LWC accountOrdersTotal (page Compte)
```

| Composant | Responsabilité |
|---|---|
| `OrderTrigger` | Point d'entrée unique, sans logique : un trigger par objet garantit l'ordre d'exécution |
| `OrderTriggerHandler` | Avant la sauvegarde : calcule les montants nets. Après : recalcule le chiffre d'affaires des comptes concernés |
| `OrderService` | `computeNetAmounts`, `getAccountIdsWithActivationChange`, constante `STATUS_ACTIVATED` |
| `AccountRevenueService` | `updateRevenue(Set<Id>)` : une requête `SUM ... GROUP BY`, une mise à jour |
| `AccountRevenueBatch` | Recalcul de masse ; ne sélectionne que les comptes ayant une commande activée |
| `AccountOrdersController` | `getActivatedOrdersTotal(accountId)`, `cacheable=true` |
| LWC `accountOrdersTotal` | Bandeau vert « Total des Commandes : X » ou bandeau rouge d'erreur |
| `Account_Record_Page` | Page Lightning des comptes intégrant le composant |
| `TestDataFactory` | Fabrique des données de test réutilisables |

### Extrait : calcul groupé du chiffre d'affaires

```apex
for (AggregateResult result : [
    SELECT AccountId, SUM(TotalAmount) total
    FROM Order
    WHERE AccountId IN :accountIds AND Status = :OrderService.STATUS_ACTIVATED
    GROUP BY AccountId
]) {
    Id accountId = (Id) result.get('AccountId');
    accountsToUpdate.get(accountId).Chiffre_d_affaire__c = (Decimal) result.get(TOTAL_ALIAS);
}
update accountsToUpdate.values();
```

### Conventions de nommage

Le code suit les conventions Java : classes en PascalCase, méthodes et variables en camelCase, constantes en UPPER_SNAKE_CASE, noms anglais explicites, annotations en PascalCase (`@IsTest`).

| Avant | Après |
|---|---|
| `CalculMontant` + `UpdateAccountCA` | `OrderTrigger` |
| `MyTeamOrdersController.getSumOrdersByAccount` | `AccountOrdersController.getActivatedOrdersTotal` |
| `UpdateAllAccounts` / `testUpdateAllAccounts` | `AccountRevenueBatch` / `AccountRevenueBatchTest` |
| LWC `orders` | LWC `accountOrdersTotal` |

Les noms d'API des champs (`Chiffre_d_affaire__c`, `NetAmount__c`, `ShipmentCost__c`) sont conservés : les renommer casserait les données et les intégrations existantes.

### Choix de sécurité

- `AccountRevenueService` est en **`without sharing`** : le chiffre d'affaires doit inclure toutes les commandes du compte, même celles que l'utilisateur ne voit pas. C'était déjà le comportement de l'ancien trigger, exécuté en mode système.
- `AccountOrdersController` est en **`with sharing`** avec `WITH USER_MODE` : le composant respecte les droits de l'utilisateur connecté.

### Contrôle qualité

| Outil | Résultat |
|---|---|
| ESLint (`@salesforce/eslint-config-lwc`) | 0 erreur |
| Salesforce Code Analyzer (PMD) | 0 violation de sévérité haute ; violations modérées conservées et justifiées (dispatch dans le trigger, paramètres de `TestDataFactory`, `finish` vide imposé par l'interface `Batchable`) |

## 4. Tests et couverture

Le détail figure dans le rapport de tests (livrable 1). En résumé :

| Type | Nombre | Résultat |
|---|---|---|
| Tests unitaires et d'intégration Apex | 14 | 14 réussis, couverture de l'organisation 100 % |
| Tests Jest du LWC | 3 | 3 réussis, couverture 100 % |
| Import API Bulk de 250 lignes | 1 | 250 / 250 corrects |

Les scénarios de volume (150 et 200 commandes) reproduisent les bugs d'origine et prouvent leur correction.

<figure><img src="docs/screenshots/01-lwc-total-commandes.jpg"><figcaption>Le composant sur la page Compte après correction.</figcaption></figure>

## 5. Performance

Le détail figure dans le rapport de performance (livrable 3).

| Mesure | Avant | Après |
|---|---|---|
| 150 commandes activées en une transaction | Échec (101 requêtes) | 1 requête |
| Activation de 40 commandes | 40 SOQL, 262 ms CPU | 1 SOQL, 71 ms CPU |
| Batch, 500 comptes | 10 lots, 22,3 s | 1 lot, 3 s |
| Recalcul hebdomadaire du chiffre d'affaires | Plusieurs heures | Supprimé (inutile) |

## 6. Guide du pipeline CI/CD

### 6.1 Flux de branches

```
feature/xxx ──PR──► dev ──PR──► main ──push──► Déploiement Salesforce
     │                 │            │
     └ validation      └ validation └ RunLocalTests + déploiement
       (test)            (test)       (production)
```

Les branches de fonctionnalité partent de `dev`. Une pull request vers `dev`, puis de `dev` vers `main`, déclenche une **validation** : les tests s'exécutent sans rien modifier dans l'org. La fusion dans `main` déclenche le **déploiement réel**.

### 6.2 Environnements

| Environnement GitHub | Déclencheur | Action Salesforce |
|---|---|---|
| `test` | Pull request vers `dev` ou `main` | `sf project deploy validate` : déploiement simulé avec tous les tests, sans modification |
| `production` | Push sur `main` | `sf project deploy start` : déploiement réel avec tous les tests |

La note de cadrage ne prévoit qu'une seule org (Developer Edition). Les deux environnements GitHub ciblent donc la même org, mais avec un comportement différent : validation sans modification, puis déploiement. Pour ajouter une sandbox de test, il suffit de définir un secret `SFDX_AUTH_URL` propre à l'environnement `test`.

### 6.3 Étapes du workflow `.github/workflows/salesforce-ci-cd.yml`

| Job / étape | Commande | Rôle |
|---|---|---|
| **Lint et tests Jest** | `npm ci`, `npx eslint`, `npx sfdx-lwc-jest --coverage` | Qualité du LWC, avant tout appel à Salesforce |
| Installation | `npm install --global @salesforce/cli`, `sf plugins install sfdx-git-delta` | Outils de déploiement (Node 22) |
| Authentification | `sf org login sfdx-url --sfdx-url-file` | Connexion à l'org via le secret `SFDX_AUTH_URL` (jamais écrit dans le code) |
| Delta | `sf sgd source delta --from <base> --to HEAD` | Ne déploie que les métadonnées modifiées ; génère aussi les suppressions |
| Validation (PR) | `sf project deploy validate --test-level RunLocalTests` | Vérifie le déploiement et les tests sans rien modifier |
| Déploiement (`main`) | `sf project deploy start --test-level RunLocalTests` | Déploie réellement si tous les tests passent |

Extrait :

```yaml
- name: Déployer sur Salesforce (main)
  if: github.event_name == 'push' && steps.delta.outputs.has_changes == 'true'
  run: >
    sf project deploy start
    --manifest .temp/package/package.xml
    --post-destructive-changes .temp/destructiveChanges/destructiveChanges.xml
    --test-level RunLocalTests
    --ignore-warnings
    --wait 30
```

<figure><img src="docs/screenshots/07-pipeline-deploiement-main.jpg"><figcaption>Exécution du déploiement automatique après la fusion dans main.</figcaption></figure>

### 6.4 Mise en place

1. Se connecter à l'org avec la CLI : `sf org login web --alias P9`.
2. Enregistrer la clé d'accès comme secret GitHub, sans l'afficher :
   ```bash
   sf org display --target-org P9 --verbose --json \
     | node -e "process.stdout.write(JSON.parse(require('fs').readFileSync(0)).result.sfdxAuthUrl)" \
     | gh secret set SFDX_AUTH_URL --repo <propriétaire>/<dépôt>
   ```
3. Ouvrir une pull request : le pipeline valide. Fusionner dans `main` : le pipeline déploie.

### 6.5 Problèmes rencontrés pendant la mise en place

| Symptôme | Cause | Correction |
|---|---|---|
| Le workflow fourni ne s'exécutait pas | Fichier `main_deploy` sans extension `.yml` | Nouveau fichier `salesforce-ci-cd.yml` |
| `markAsUncloneable is not a function` | La dernière Salesforce CLI exige Node 22 | `node-version: 22` |
| `No directory found at .temp` | sfdx-git-delta exige un dossier de sortie existant | `mkdir -p .temp` |
| Anciens triggers toujours actifs après déploiement | Un déploiement ne supprime rien par défaut | `--post-destructive-changes` généré par le delta |

## 7. Bonnes pratiques d'utilisation et de maintenance

**Développement**

- Un seul trigger par objet, sans logique : ajouter le traitement dans le handler et un service.
- Ne jamais écrire de requête SOQL ni de DML dans une boucle : collecter les identifiants, puis traiter le lot.
- Toujours tester avec au moins 200 enregistrements, la taille d'un lot Data Loader.
- Utiliser `TestDataFactory` pour toute nouvelle donnée de test, et toujours écrire des assertions.
- Conserver `with sharing` sur les contrôleurs exposés à l'interface ; justifier tout `without sharing` par un commentaire.
- Respecter les conventions de nommage Java et lancer ESLint et Code Analyzer avant chaque pull request.

**Déploiement**

- Ne jamais pousser directement sur `main` : toujours passer par `dev` et une pull request validée par le pipeline.
- Ne jamais écrire de clé, de mot de passe ou d'URL d'authentification dans le dépôt : utiliser les secrets GitHub.
- Renouveler le secret `SFDX_AUTH_URL` si l'utilisateur de déploiement change de mot de passe ou si la connexion est révoquée.

**Exploitation**

- Attribuer le permission set `Order_Revenue_Access` à tout utilisateur qui doit voir les montants.
- Lancer le recalcul de masse uniquement après une migration de données :
  `Database.executeBatch(new AccountRevenueBatch(), AccountRevenueBatch.DEFAULT_CHUNK_SIZE);`
- Ne pas planifier de recalcul hebdomadaire : la mise à jour des prix produits ne modifie pas le chiffre d'affaires.

## 8. Arborescence du dépôt

```
force-app/main/default/
  classes/        services, handler, contrôleur, batch, tests, TestDataFactory
  triggers/       OrderTrigger
  lwc/            accountOrdersTotal (+ __tests__)
  flexipages/     Account_Record_Page
  objects/        champs personnalisés, page par défaut des comptes
  permissionsets/ Order_Revenue_Access
scripts/          scripts de mesure de performance et données d'import
docs/             analyse, résultats par étape, captures d'écran
.github/workflows/salesforce-ci-cd.yml
```
