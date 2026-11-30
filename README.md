# Projet 9 — Optimisation de l'application Salesforce de Fasha

Projet OpenClassrooms (parcours Développeur Salesforce) : correction, refactorisation, optimisation et déploiement continu de l'application Salesforce de Fasha, distributeur de vêtements.

[![Salesforce CI/CD](https://github.com/NatanOuaki/OpenClassrooms-Projet09-Fasha/actions/workflows/salesforce-ci-cd.yml/badge.svg)](https://github.com/NatanOuaki/OpenClassrooms-Projet09-Fasha/actions/workflows/salesforce-ci-cd.yml)

## Résultats

| | Avant | Après |
|---|---|---|
| 150 commandes activées en une fois | Erreur `Too many SOQL queries: 101` | 1 requête |
| `NetAmount__c` après import en masse | 1 commande sur 10 correcte | 250 / 250 |
| Chiffre d'affaires du compte | Compté en double | Exact |
| Recalcul de 500 comptes | 22,3 s, 10 lots | 3 s, 1 lot |
| Tests Apex / couverture | 1 test sans assertion | 14 tests, 100 % |

## Architecture

```
OrderTrigger
  └─ OrderTriggerHandler
       ├─ OrderService            NetAmount__c, détection d'activation
       └─ AccountRevenueService   chiffre d'affaires (requête agrégée)
AccountRevenueBatch ─► AccountRevenueService (migrations de données)
AccountOrdersController ◄─ LWC accountOrdersTotal (page Compte)
```

## Installation

```bash
git clone https://github.com/NatanOuaki/OpenClassrooms-Projet09-Fasha.git
cd OpenClassrooms-Projet09-Fasha
npm ci
sf org login web --alias P9
sf project deploy start --target-org P9 --test-level RunLocalTests
sf org assign permset --name Order_Revenue_Access --target-org P9
```

## Tests

```bash
npx sfdx-lwc-jest --coverage                                          # tests du LWC
sf apex run test --target-org P9 --test-level RunLocalTests --code-coverage   # tests Apex
```

## CI/CD

Le pipeline `.github/workflows/salesforce-ci-cd.yml` :

- **pull request vers `dev` ou `main`** : ESLint, tests Jest, puis validation du déploiement avec `RunLocalTests` (environnement `test`) ;
- **push sur `main`** : mêmes contrôles, puis déploiement des métadonnées modifiées (`sfdx-git-delta`) avec `RunLocalTests` (environnement `production`).

Flux de branches : `feature/…` → `dev` → `main`. L'accès à l'org se fait par le secret GitHub `SFDX_AUTH_URL`.

## Documentation

| Fichier | Contenu |
|---|---|
| [docs/00-brief-projet.md](docs/00-brief-projet.md) | Brief complet du projet |
| [docs/01-analyse-problematiques.md](docs/01-analyse-problematiques.md) | Analyse et priorisation des anomalies |
| [docs/02-resultats-corrections.md](docs/02-resultats-corrections.md) | Corrections et mesures avant / après |
| [docs/03-refactorisation.md](docs/03-refactorisation.md) | Refactorisation et conventions de nommage |
| [docs/04-performance.md](docs/04-performance.md) | Optimisation de la performance |
