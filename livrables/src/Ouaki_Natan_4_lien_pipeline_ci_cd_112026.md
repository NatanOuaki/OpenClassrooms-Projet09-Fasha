# Pipeline CI/CD GitHub Actions

<div class="meta">Projet 9 — Optimisation de l'application Salesforce de Fasha · Natan Ouaki · novembre 2026</div>

## Liens

| Élément | Lien |
|---|---|
| Fichier du pipeline | <https://github.com/NatanOuaki/OpenClassrooms-Projet09-Fasha/blob/main/.github/workflows/salesforce-ci-cd.yml> |
| Historique des exécutions | <https://github.com/NatanOuaki/OpenClassrooms-Projet09-Fasha/actions> |

## Fonctionnement

```
feature/xxx ──PR──► dev ──PR──► main ──push──► Déploiement Salesforce
                 validation   validation      RunLocalTests + déploiement
                  (test)        (test)          (production)
```

| Déclencheur | Environnement | Étapes |
|---|---|---|
| Pull request vers `dev` ou `main` | `test` | ESLint → tests Jest → connexion à l'org → delta → **validation** du déploiement avec `RunLocalTests` |
| Push sur `main` | `production` | ESLint → tests Jest → connexion à l'org → delta → **déploiement** avec `RunLocalTests` |

- **Tests automatisés** : tests Jest du LWC, puis les 14 tests Apex à chaque validation et à chaque déploiement. Un seul échec bloque le déploiement.
- **Déploiement automatisé** : seules les métadonnées modifiées sont déployées, grâce à `sfdx-git-delta` ; les composants supprimés du code sont aussi supprimés de l'org.
- **Sécurité** : l'accès à Salesforce passe par le secret GitHub `SFDX_AUTH_URL`, jamais présent dans le code.

## Exécution

<figure><img src="docs/screenshots/06-pipeline-github-actions.jpg"><figcaption>Exécutions du pipeline : chaque pull request (validation) puis le push sur main (déploiement), toutes réussies.</figcaption></figure>

<figure><img src="docs/screenshots/07-pipeline-deploiement-main.jpg"><figcaption>Déploiement automatique déclenché par la fusion dans main : lint et Jest, puis déploiement Salesforce (14/14 tests Apex).</figcaption></figure>

| Exécution | Déclencheur | Résultat |
|---|---|---|
| PR #2 : page Compte vers `dev` | Pull request | Validation réussie, 14 / 14 tests Apex |
| PR #4 : `dev` vers `main` | Pull request | Validation réussie, 14 / 14 tests Apex, suppressions incluses |
| Fusion dans `main` | Push | Déploiement réussi, 14 / 14 tests Apex |

Le guide complet de mise en place figure dans la documentation technique (livrable 5).
