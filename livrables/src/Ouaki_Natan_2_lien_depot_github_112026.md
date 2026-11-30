# Dépôt GitHub du code maintenu et amélioré

<div class="meta">Projet 9 — Optimisation de l'application Salesforce de Fasha · Natan Ouaki · novembre 2026</div>

## Lien

> **<https://github.com/NatanOuaki/OpenClassrooms-Projet09-Fasha>**

La branche **`main`** contient la version déployée sur Salesforce. L'historique Git conserve le code d'origine et chaque étape de correction.

## Contenu du dépôt

| Dossier | Contenu |
|---|---|
| `force-app/main/default/classes` | `OrderTriggerHandler`, `OrderService`, `AccountRevenueService`, `AccountRevenueBatch`, `AccountOrdersController`, `TestDataFactory` et les classes de test |
| `force-app/main/default/triggers` | `OrderTrigger`, l'unique trigger sur Order |
| `force-app/main/default/lwc` | Composant `accountOrdersTotal` et ses tests Jest |
| `force-app/main/default/flexipages` | Page Lightning des comptes intégrant le composant |
| `force-app/main/default/permissionsets` | `Order_Revenue_Access` |
| `.github/workflows` | Pipeline CI/CD `salesforce-ci-cd.yml` |
| `scripts/` | Scripts de mesure de performance et fichier d'import en masse |
| `docs/` | Analyse des problèmes, résultats de chaque étape, captures d'écran |

## Historique des corrections

| Commit | Étape |
|---|---|
| `docs: analyse et priorisation des problématiques` | 1 — Analyse |
| `fix: bulkifie les triggers Order et corrige le LWC du total des commandes` | 2 — Corrections |
| `refactor: un trigger par objet, handler et services, conventions de nommage Java` | 3 — Refactorisation |
| `perf: batch ciblé sur les comptes avec commandes activées` | 4 — Performance |
| `ci: pipeline GitHub Actions de validation et de déploiement Salesforce` | 5 — CI/CD |
| `feat: page Compte avec le composant du total des commandes` | 6 — Recette |

Chaque étape a été développée sur une branche `feature/…`, fusionnée dans `dev` puis dans `main` par pull request.

## Résultats clés

- 14 tests Apex réussis, couverture de code de l'organisation de **100 %** (75 % exigés).
- Plus aucune erreur au-delà de 100 commandes ; `NetAmount__c` correct sur les imports en masse.
- Recalcul du chiffre d'affaires 7 fois plus rapide en moyenne sur le jeu de test.
