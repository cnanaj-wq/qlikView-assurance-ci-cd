# QlikView Assurance CI/CD

[![CI](https://github.com/cnanaj-wq/qlikView-assurance-ci-cd/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/cnanaj-wq/qlikView-assurance-ci-cd/actions/workflows/ci.yml)
[![Promotion](https://github.com/cnanaj-wq/qlikView-assurance-ci-cd/actions/workflows/qlikview-promotion.yml/badge.svg?branch=main)](https://github.com/cnanaj-wq/qlikView-assurance-ci-cd/actions/workflows/qlikview-promotion.yml)
[![Reload](https://github.com/cnanaj-wq/qlikView-assurance-ci-cd/actions/workflows/qlikview-reload.yml/badge.svg?branch=main)](https://github.com/cnanaj-wq/qlikView-assurance-ci-cd/actions/workflows/qlikview-reload.yml)
[![Rollback](https://github.com/cnanaj-wq/qlikView-assurance-ci-cd/actions/workflows/qlikview-rollback.yml/badge.svg?branch=main)](https://github.com/cnanaj-wq/qlikView-assurance-ci-cd/actions/workflows/qlikview-rollback.yml)

![QlikView](https://img.shields.io/badge/QlikView-BI-009845?logo=qlik&logoColor=white)
![PowerShell](https://img.shields.io/badge/PowerShell-Automation-5391FE)
![GitHub Actions](https://img.shields.io/badge/GitHub_Actions-CI%2FCD-2088FF?logo=githubactions&logoColor=white)
![Windows](https://img.shields.io/badge/Windows-Self--hosted-0078D6)

![Data Quality](https://img.shields.io/badge/Data_Quality-Quality_Gates-16865c)
![Observability](https://img.shields.io/badge/Observability-MCO-7952B3)
![Environments](https://img.shields.io/badge/Environments-DEV%20%7C%20UAT%20%7C%20PPROD%20%7C%20PROD-0078D6)
![Data](https://img.shields.io/badge/Data-Synthetic-e67e22)


**Industrialisation, qualité des données et observabilité d'une plateforme décisionnelle dans le secteur de l'assurance.**

[`▶ CI`](https://github.com/cnanaj-wq/qlikView-assurance-ci-cd/actions/workflows/ci.yml) · [`▶ Promotion`](https://github.com/cnanaj-wq/qlikView-assurance-ci-cd/actions/workflows/qlikview-promotion.yml) · [`▶ Rechargement`](https://github.com/cnanaj-wq/qlikView-assurance-ci-cd/actions/workflows/qlikview-reload.yml) · [`▶ Restauration`](https://github.com/cnanaj-wq/qlikView-assurance-ci-cd/actions/workflows/qlikview-rollback.yml)

`QlikView` `GitHub Actions` `PowerShell` `CI/CD` `Data Quality` `DataOps` `Observability` `Data Governance` `MCO`

---

## Présentation du projet

Comment éviter de diffuser un montant de primes erroné alors que le rechargement QlikView s'est terminé sans erreur ?

Comment identifier rapidement la version responsable d'un incident de production, retrouver les données utilisées et restaurer la dernière version validée ?

Ce projet propose une réponse à ces problématiques à travers l'industrialisation d'une chaîne décisionnelle QlikView dans le secteur de l'assurance.

Il couvre l'ensemble du cycle de vie d'une application BI, depuis le développement jusqu'à sa mise en production et sa supervision opérationnelle.

### Objectifs

- Automatiser les déploiements entre les environnements.
- Garantir la qualité et l'intégrité des données.
- Sécuriser les indicateurs financiers avant leur diffusion.
- Détecter les régressions fonctionnelles et techniques.
- Superviser les performances des rechargements.
- Assurer la traçabilité des versions déployées.
- Faciliter le diagnostic des incidents et les opérations de reprise.
- Centraliser les indicateurs de maintien en conditions opérationnelles.
- Réduire les interventions manuelles et les risques opérationnels.

> **Périmètre du démonstrateur**
>
> Les données utilisées sont synthétiques. Les environnements DEV, UAT, PPROD et PROD correspondent à quatre espaces de déploiement isolés logiquement sur un runner Windows.
>
> La production désigne le dernier environnement du démonstrateur. La diffusion sur une infrastructure QlikView Server ou Publisher constitue une évolution cible.

---

## Démo interactive

**[Ouvrir la démo en ligne](https://cnanaj-wq.github.io/qlikView-assurance-ci-cd/)**

Glissez une erreur dans les primes d'assurance et regardez les contrôles arrêter la livraison avant la production. La démo refait le calcul et les six contrôles du script QlikView dans le navigateur, puis présente les 26 livraisons réelles.

Pour la lancer en local :

```powershell
python -m http.server 8000 --directory docs
```

Ouvrir ensuite `http://localhost:8000`. Les données viennent des fichiers du projet par [generer_demo.py](scripts/generer_demo.py). L'historique des livraisons, dans `logs/`, n'est pas versionné : la régénération se lance donc sur le poste du projet.

---

## Tableau de bord d'observabilité

Le tableau de bord centralise les informations issues des livraisons, des journaux d'exécution, des contrôles qualité et des manifestes de déploiement.

Il permet aux équipes BI, Data et Exploitation de disposer d'une vision consolidée de la plateforme.

### Vue d'ensemble

[![Vue d'ensemble de la plateforme QlikView Assurance](img/vue_ensemble.webp)](img/vue_ensemble.webp)

*Suivi des livraisons, des versions actives, des incidents et du taux de réussite par environnement.*

### Indicateurs opérationnels

Résultats observés sur la période du 26 au 27 décembre 2026.

| Indicateur | Résultat |
|---|---:|
| Livraisons analysées | **26** |
| Livraisons réussies | **22** |
| Livraisons en échec | **4** |
| Taux de réussite global | **85 %** |
| Taux de réussite en PROD | **100 %** |
| Environnements en service | **4/4** |
| Contrôles qualité réussis | **286/286** |
| QVD contrôlés | **130** |
| QVD conformes | **100 %** |
| Durée médiane des rechargements | **14,7 s** |
| Incidents résolus | **4/4** |
| Versions dont l'intégrité est vérifiée | **21/22** |

Les 26 livraisons correspondent aux passages individuels dans les différents environnements. Une promotion complète de DEV à PROD représente quatre livraisons.

Les données historiques présentées ont été reconstituées à partir des dossiers de livraison.

### Explorer le tableau de bord

*Cliquer sur une capture pour l'afficher en grand.*

| **Performance** | **Qualité des données** |
|:---:|:---:|
| [![Performance](img/performance.webp)](img/performance.webp) | [![Qualité des données](img/data_quality.webp)](img/data_quality.webp) |
| Durées ETL, Reporting, évolution des temps de traitement et détection des dérives. | Contrôles QVD, volumétrie, schémas, intégrité des données et validation des KPI financiers. |
| **Incidents et rollback** | **Gouvernance** |
| [![Incidents et rollback](img/incident_rollback.webp)](img/incident_rollback.webp) | [![Gouvernance](img/Gouvernance.webp)](img/Gouvernance.webp) |
| Diagnostic des incidents, délais de reprise, préservation des versions et suivi des restaurations. | Traçabilité des livraisons, intégrité des versions, modifications des sources et surveillance des habilitations. |

---

## Sommaire

- [1. Contexte métier](#1-contexte-métier)
- [2. Architecture technique](#2-architecture-technique)
- [3. Organisation du projet](#3-organisation-du-projet)
- [4. Industrialisation CI/CD](#4-industrialisation-cicd)
- [5. Data Quality](#5-data-quality)
- [6. Gestion des versions](#6-gestion-des-versions)
- [7. Observabilité et MCO](#7-observabilité-et-mco)
- [8. Gestion des incidents et rollback](#8-gestion-des-incidents-et-rollback)
- [9. Sécurité et gouvernance](#9-sécurité-et-gouvernance)
- [10. Résultats de la promotion](#10-résultats-de-la-promotion)
- [11. Installation et exécution](#11-installation-et-exécution)
- [12. Évolutions envisagées](#12-évolutions-envisagées)

---

## 1. Contexte métier

Dans le secteur de l'assurance, les équipes de gestion, de pilotage et de contrôle financier doivent disposer d'indicateurs fiables, cohérents et reproductibles.

Une erreur de transformation, un doublon de contrat ou une mauvaise affectation temporelle d'une prime peuvent entraîner des écarts dans les tableaux de bord sans interrompre le traitement technique.

Le projet reproduit une chaîne décisionnelle permettant de traiter les principales données d'une activité d'assurance.

### Domaines fonctionnels

- Clients
- Contrats
- Sinistres
- Primes
- Historique des primes

### Indicateurs métier

| Indicateur | Description | Valeur de référence |
|---|---|---:|
| Primes émises | Montant des primes émises | 1 800,00 € |
| PENA | Primes émises non acquises | 542,47 € |
| PANE | Primes acquises non émises | 350,00 € |
| **Primes acquises** | Montant rattaché à la période | **1 607,53 €** |

### Exemple de rapprochement financier

La règle simplifiée retenue pour le jeu de démonstration est la suivante.

```text
Primes acquises = Primes émises - PENA + PANE

1 800,00 € - 542,47 € + 350,00 € = 1 607,53 €
```

Les montants de référence sont exprimés en centimes afin de sécuriser les comparaisons financières.

Le référentiel est disponible dans [tests/reference/controles.json](tests/reference/controles.json).

Toute évolution de la règle métier implique une validation des nouvelles valeurs attendues avec le responsable métier.

---

## 2. Architecture technique

L'architecture repose sur une séparation entre les traitements de données, la restitution décisionnelle, l'orchestration et les contrôles de livraison.

[![Architecture QlikView Assurance CI/CD](docs/architecture/qlikview-assurance.svg)](docs/architecture/qlikview-assurance.svg)

[Schéma modifiable Draw.io](docs/architecture/qlikview-assurance.drawio) · [Ouvrir diagrams.net](https://app.diagrams.net/)

### Technologies utilisées

| Technologie | Rôle |
|---|---|
| QlikView Desktop | Moteur de traitement et de restitution |
| QVW | Applications décisionnelles |
| QVS | Scripts d'extraction et de transformation |
| QVD | Stockage intermédiaire des données |
| Git | Gestion des versions |
| GitHub Actions | Orchestration CI/CD |
| PowerShell | Automatisation des traitements et des contrôles |
| Windows Self-hosted Runner | Exécution des traitements QlikView |
| JSON | Manifestes, contrôles et métadonnées |
| SHA-256 | Vérification de l'intégrité des fichiers |
| Draw.io | Documentation de l'architecture |

### Architecture applicative

```mermaid
flowchart TD

    A["Sources de données assurance"] --> B["QlikView ETL"]

    B --> C["Extraction"]
    C --> D["Transformation"]
    D --> E["Production des QVD"]

    E --> F["Clients"]
    E --> G["Contrats"]
    E --> H["Sinistres"]
    E --> I["Primes"]
    E --> J["Historique des primes"]

    F --> K["QlikView Reporting"]
    G --> K
    H --> K
    I --> K
    J --> K

    K --> L{"Contrôles qualité et KPI"}

    L -->|Conformes| M["Activation de la version"]
    L -->|Non conformes| N["Blocage de la livraison"]

    M --> O["Journalisation"]
    N --> O

    O --> P["Tableau de bord d'observabilité"]
```

### Applications QlikView

| Application | Responsabilité |
|---|---|
| `01_Assurance_ETL.qvw` | Extraction, transformation et génération des QVD |
| `02_Assurance_Reporting.qvw` | Chargement des QVD, modèle décisionnel et restitution |

Cette séparation permet de mutualiser les données, de limiter les traitements redondants et de faciliter la maintenance des applications.

---

## 3. Organisation du projet

### Arborescence du dépôt

```text
qlikView-assurance-ci-cd/
│
├── .github/
│   └── workflows/
│       ├── ci.yml
│       ├── runner_test.yml
│       ├── qlikview-deploy.yml
│       ├── qlikview-reload.yml
│       ├── qlikview-promotion.yml
│       └── qlikview-rollback.yml
│
├── app/
│   ├── 01_Assurance_ETL.qvw
│   └── 02_Assurance_Reporting.qvw
│
├── scripts/
│   ├── 00_config/
│   │   └── 00_environnement.qvs
│   │
│   ├── 01_extract/
│   │   └── 01_inline.qvs
│   │
│   ├── 02_transform/
│   │   ├── 01_primes.qvs
│   │   └── 02_historique_primes.qvs
│   │
│   ├── 03_load/
│   │   ├── 01_store_qvd.qvs
│   │   └── 02_store_historique_primes.qvs
│   │
│   ├── generer_demo.py
│   └── deployment/
│       ├── qlikview-reload.ps1
│       ├── promotion-controls.ps1
│       └── promotion-manifest.ps1
│
├── tests/
│   ├── ci/
│   ├── reference/
│   │   └── controles.json
│   ├── 01_controle_primes.qvs
│   └── 02_controle_historique_primes.qvs
│
├── docs/
│   ├── index.html, demo.js, demo.css, donnees.js
│   ├── socle/
│   └── architecture/
│       ├── qlikview-assurance.drawio
│       └── qlikview-assurance.svg
│
├── img/
│   ├── vue_ensemble.webp
│   ├── performance.webp
│   ├── data_quality.webp
│   ├── incident_rollback.webp
│   └── Gouvernance.webp
│
├── .gitattributes
├── .gitignore
└── README.md
```

### Principes d'organisation

- Séparation des applications et des scripts.
- Externalisation des traitements QlikView dans des fichiers QVS.
- Centralisation de la configuration.
- Séparation des traitements ETL et Reporting.
- Centralisation des contrôles qualité.
- Versionnement des référentiels métier.
- Exclusion des données générées et des journaux du dépôt Git.

---

## 4. Industrialisation CI/CD

L'objectif est de rendre les livraisons reproductibles, contrôlées et traçables.

Un seul déclenchement permet de parcourir l'ensemble des environnements jusqu'à la cible sélectionnée.

### Cycle de promotion

```mermaid
flowchart TD

    A["GitHub Actions"] --> B["Validation CI"]

    B --> C["DEV"]
    C --> D{"Validation DEV"}

    D -->|Succès| E["UAT"]
    E --> F{"Validation UAT"}

    F -->|Succès| G["PPROD"]
    G --> H{"Validation PPROD"}

    H -->|Succès| I["PROD"]
    I --> J{"Validation PROD"}

    J -->|Succès| K["Version activée"]

    D -->|Échec| L["Arrêt de la promotion"]
    F -->|Échec| L
    H -->|Échec| L
    J -->|Échec| L

    L --> M["Diagnostic et reprise si nécessaire"]

    K --> N["Bilan de livraison"]
    M --> N
```

### Workflows GitHub Actions

| Workflow | Responsabilité |
|---|---|
| [ci.yml](.github/workflows/ci.yml) | Intégration continue et validation du dépôt |
| [runner_test.yml](.github/workflows/runner_test.yml) | Vérification du runner Windows |
| [qlikview-deploy.yml](.github/workflows/qlikview-deploy.yml) | Simulation des vérifications préalables au déploiement |
| [qlikview-reload.yml](.github/workflows/qlikview-reload.yml) | Rechargement indépendant des applications |
| [qlikview-promotion.yml](.github/workflows/qlikview-promotion.yml) | Promotion automatisée multi-environnements |
| [qlikview-rollback.yml](.github/workflows/qlikview-rollback.yml) | Simulation et restauration d'une version précédente |

### Environnements

| Environnement | Répertoire | Objectif |
|---|---|---|
| DEV | `01_dev` | Développement et validation technique |
| UAT | `02_uat` | Recette fonctionnelle |
| PPROD | `03_pprod` | Validation avant production |
| PROD | `04_prod` | Activation de la version validée |

### Étapes d'une promotion

1. Validation du dépôt et des scripts.
2. Exécution des tests automatisés.
3. Vérification du compte d'exécution.
4. Contrôle des répertoires et des permissions.
5. Préparation de la version candidate.
6. Calcul et comparaison des empreintes SHA-256.
7. Configuration de l'environnement cible.
8. Rechargement de l'application ETL.
9. Contrôle des fichiers QVD.
10. Rechargement de l'application Reporting.
11. Validation des contrôles qualité.
12. Vérification des KPI métier.
13. Contrôle des performances.
14. Génération des manifestes de livraison.
15. Activation de la version et vérification finale.
16. Archivage des journaux et génération du bilan.

Chaque environnement repart du même commit et vérifie l'empreinte de 11 fichiers sources avant l'adaptation de la configuration locale.

Les applications sont ensuite rechargées dans chaque environnement.

La CI utilise un simulateur pour tester les mécanismes de rechargement. Les traitements QlikView réels sont exécutés sur le runner Windows dédié.

---

## 5. Data Quality

La qualité des données constitue une condition de passage entre les environnements.

Un rechargement techniquement réussi peut être refusé si les données produites présentent une anomalie fonctionnelle.

### Contrôles automatisés

| Identifiant | Contrôle | Criticité |
|---|---|---|
| DQ01 | Volumétrie des primes | Bloquant |
| DQ02 | Unicité et présence des identifiants | Bloquant |
| DQ03 | Validité des dates | Bloquant |
| DQ04 | Validité des montants | Bloquant |
| DQ05 | Cohérence financière | Bloquant |
| DQ06 | Concordance avec les totaux de référence | Bloquant |

Le contrôle des primes doit produire exactement un `PASS` par règle.

Un statut `FAIL`, un statut `SKIP` ou une preuve de contrôle manquante bloque la promotion.

### Contrôle des QVD

| QVD | Lignes attendues |
|---|---:|
| Clients | 5 |
| Contrats | 6 |
| Sinistres | 5 |
| Primes | 8 |
| Primes_Historique | 48 |
| **Total** | **72** |

Les contrôles portent notamment sur :

- La présence des fichiers QVD.
- La lecture de leurs en-têtes XML.
- La conformité des champs attendus.
- La volumétrie.
- La cohérence entre les QVD et le Reporting.
- Les résultats des indicateurs financiers.
- L'intégrité de l'historique des primes.

### Résultats observés

| Indicateur | Résultat |
|---|---:|
| Contrôles exécutés | 286 |
| Contrôles réussis | 286 |
| Contrôles en écart | 0 |
| Contrôles non exécutés | 104 |
| Fichiers QVD contrôlés | 130 |
| Taux de conformité des QVD | 100 % |

Le taux de réussite de 100 % porte sur les contrôles effectivement exécutés. Les contrôles absents des anciennes versions ou des livraisons interrompues sont comptabilisés séparément.

[Consulter le tableau de bord Data Quality](img/data_quality.webp)

### Scripts de contrôle

- [Contrôle des primes](tests/01_controle_primes.qvs)
- [Contrôle de l'historique](tests/02_controle_historique_primes.qvs)
- [Référentiel des contrôles](tests/reference/controles.json)

---

## 6. Gestion des versions

Chaque livraison dispose d'un identifiant permettant de relier une application déployée à son exécution GitHub Actions.

### Convention de nommage

```text
build-<github_run_id>-<run_attempt>
```

Exemple de version déployée.

```text
build-52124521315-1
```

### Architecture locale des déploiements

Les répertoires de déploiement sont conservés en dehors du périmètre versionné par Git.

```text
deployments/
│
├── 01_dev/
│   ├── CURRENT.txt
│   └── build-52124521315-1/
│       ├── app/
│       ├── scripts/
│       ├── data/
│       │   └── qvd/
│       ├── tests/
│       ├── logs/
│       ├── deploy.json
│       ├── controles.json
│       ├── source.sha256
│       └── release.sha256
│
├── 02_uat/
│   └── CURRENT.txt
│
├── 03_pprod/
│   └── CURRENT.txt
│
├── 04_prod/
│   └── CURRENT.txt
│
└── journal/
    ├── DEV.log
    ├── UAT.log
    ├── PPROD.log
    ├── PROD.log
    └── promotion-52124521315.log
```

Chaque environnement conserve ses propres versions.

### Fichiers de traçabilité

| Fichier | Responsabilité |
|---|---|
| `CURRENT.txt` | Identification de la version active |
| `deploy.json` | Métadonnées de la livraison |
| `controles.json` | Résultats des contrôles et durées |
| `source.sha256` | Empreintes des fichiers sources |
| `release.sha256` | Empreintes de la livraison |
| `*.qvw.log` | Journaux de rechargement QlikView |

### Activation d'une version

La version est initialement préparée dans un répertoire temporaire.

```text
.pending-build-52124521315-1
```

Après validation des contrôles, elle devient une version livrée.

```text
build-52124521315-1
```

Le fichier `CURRENT.txt` est ensuite mis à jour.

Cette approche permet de préparer une nouvelle livraison tout en préservant la version précédemment active jusqu'à sa validation.

---

## 7. Observabilité et MCO

L'observabilité permet aux équipes d'exploitation de comprendre le comportement de la plateforme et de prioriser les interventions.

Le tableau de bord repose sur cinq axes complémentaires.

| Vue | Questions opérationnelles |
|---|---|
| Vue d'ensemble | Quelle version est active dans chaque environnement ? |
| Performance | Quels traitements ralentissent ? |
| Qualité des données | Quels contrôles présentent des écarts ? |
| Incidents et rollback | Quelle application a échoué et quelle reprise a été effectuée ? |
| Gouvernance | Qui a livré quelle version et son intégrité est-elle préservée ? |

### Supervision des performances

[![Supervision des performances QlikView](img/performance.webp)](img/performance.webp)

La supervision permet de suivre :

- Les durées de rechargement ETL.
- Les durées de rechargement Reporting.
- Les temps moyens et médians.
- Les écarts entre deux versions.
- Les régressions de performance.
- Les variations entre environnements.

### Performances observées

| Indicateur | Résultat |
|---|---:|
| Durée médiane ETL | 5,6 s |
| Durée médiane Reporting | 9,1 s |
| Durée médiane cumulée des rechargements | 14,7 s |
| Durée moyenne ETL | 6,1 s |
| Durée moyenne Reporting | 9,2 s |
| Dérives détectées | 0 |

Ces mesures sont issues du tableau de bord sur le jeu de données de démonstration. Elles ne constituent pas une référence de dimensionnement pour une plateforme d'assurance réelle.

### Seuils de surveillance

| Contrôle | Seuil | Action |
|---|---:|---|
| Ouverture d'une application | 120 s | Timeout |
| Rechargement technique | 300 s | Timeout |
| Durée fonctionnelle ETL | 60 s | Blocage |
| Durée fonctionnelle Reporting | 60 s | Blocage |
| Dégradation de performance | Plus de 10 s et plus du double de la durée précédente | Avertissement |

### Journalisation

Les journaux permettent de retrouver les informations disponibles sur chaque exécution.

- Environnement concerné.
- Identifiant du build.
- Identifiant GitHub Actions.
- Commit associé.
- Application concernée.
- Étape exécutée.
- Durée du traitement.
- Résultat des contrôles.
- Message d'erreur disponible.
- Version précédemment active.

Une interruption précoce peut empêcher la génération de certains manifestes. Le diagnostic doit alors s'appuyer sur les journaux disponibles et les traces GitHub Actions.

### Routine de supervision

| Fréquence | Vérification |
|---|---|
| Quotidienne | État des rechargements et des livraisons |
| Quotidienne | Contrôles qualité et KPI financiers |
| Quotidienne | Incidents et versions actives |
| Hebdomadaire | Évolution des performances |
| Hebdomadaire | Analyse des incidents récurrents |
| Mensuelle | Revue des habilitations |
| Mensuelle | Vérification des mécanismes de reprise |

---

## 8. Gestion des incidents et rollback

La gestion des incidents vise à préserver la dernière version valide et à faciliter le retour au fonctionnement nominal.

[![Gestion des incidents et rollback](img/incident_rollback.webp)](img/incident_rollback.webp)

### Résultats observés

| Indicateur | Résultat |
|---|---:|
| Incidents détectés | 4 |
| Incidents résolus | 4 |
| Environnement concerné | DEV |
| Applications concernées | 1 |
| Version précédente préservée | 100 % |
| Délai moyen jusqu'à la livraison réussie suivante | 10,6 h |
| Retours arrière manuels enregistrés | 2 |
| Retours arrière automatiques enregistrés | 0 |

Les deux opérations manuelles apparaissent respectivement avec les statuts « Terminé » et « Demandé ».

Le délai de 10,6 heures correspond au temps écoulé jusqu'à la livraison réussie suivante. Il ne représente pas nécessairement une durée d'indisponibilité du service.

### Exemple d'incident

| Information | Valeur |
|---|---|
| Code incident | `RPT_001` |
| Environnement | DEV |
| Application | `02_Assurance_Reporting.qvw` |
| Symptôme | Aucun journal produit pendant la livraison |
| Cause racine | Non déterminée |
| Statut | Résolu |

### Stratégie de reprise

```mermaid
flowchart TD

    A["Incident de livraison"] --> B{"Version déjà activée ?"}

    B -->|Non| C["Préserver la version active"]
    B -->|Oui| D{"Version précédente disponible ?"}

    D -->|Oui| E["Tentative de restauration"]
    D -->|Non| F["Retrait du pointeur invalide"]

    C --> G["Diagnostic"]
    E --> H["Vérification de la restauration"]
    F --> G

    H --> G
    G --> I["Correction et nouvelle promotion"]
```

### Rollback automatique

Avant la bascule, un échec laisse la version active en place.

Après la bascule, le workflow tente de restaurer le pointeur précédent si le runner est encore disponible pour exécuter les opérations de reprise.

Lors d'une première installation sans version antérieure, le pointeur peut être retiré.

### Rollback manuel

Le workflow [QlikView Rollback](https://github.com/cnanaj-wq/qlikView-assurance-ci-cd/actions/workflows/qlikview-rollback.yml) permet de sélectionner une version précédente.

| Paramètre | Description |
|---|---|
| `environment` | Environnement cible |
| `version` | Identifiant du build à restaurer |
| `mode` | `simulation` ou `rollback` |
| `reason` | Motif de la restauration |

La procédure recommandée consiste à :

1. Identifier la dernière version valide.
2. Lancer une simulation.
3. Vérifier les résultats de la simulation.
4. Exécuter la restauration avec un motif documenté.
5. Contrôler le fichier `CURRENT.txt`.
6. Vérifier les KPI métier et le journal d'audit.

La restauration concerne uniquement l'environnement sélectionné. Elle ne modifie pas les versions des autres environnements ni les éventuelles bases de données sources externes.

---

## 9. Sécurité et gouvernance

La gouvernance repose sur la capacité à reconstituer l'historique d'une livraison, à identifier son origine et à vérifier son intégrité.

[![Gouvernance des livraisons QlikView](img/Gouvernance.webp)](img/Gouvernance.webp)

### Mécanismes de contrôle

- Identification du compte d'exécution.
- Vérification des permissions Windows.
- Contrôle des ACL.
- Vérification des répertoires de destination.
- Détection des jonctions inattendues.
- Calcul des empreintes SHA-256.
- Traçabilité du commit Git.
- Identification de l'auteur de la livraison.
- Conservation des versions précédentes.
- Journalisation des opérations de restauration.
- Prévention des promotions concurrentes.

### Indicateurs de gouvernance

| Indicateur | Résultat observé |
|---|---:|
| Livraisons réussies reliées à un commit | 100 % |
| Versions dont l'intégrité est vérifiée | 21/22 |
| Version modifiée après livraison | 1 |
| Fichiers sources modifiés | 3 |
| Modifications recensées | 11 |
| Comptes ou groupes d'écriture à surveiller par environnement | 3 |

La modification détectée après livraison nécessite une analyse pour déterminer son origine et son caractère autorisé.

Les permissions d'écriture supplémentaires doivent également faire l'objet d'une revue des droits effectifs.

### Principes de sécurité

- Appliquer le principe du moindre privilège.
- Utiliser des comptes de service dédiés.
- Limiter les permissions d'écriture.
- Séparer les responsabilités de développement et d'exploitation.
- Protéger les secrets et les paramètres sensibles.
- Préserver les preuves d'exécution.
- Documenter les opérations de reprise.

---

## 10. Résultats de la promotion

### Promotion complète n° 13

[Consulter l'exécution GitHub Actions](https://github.com/cnanaj-wq/qlikView-assurance-ci-cd/actions/runs/52124521315)

| Élément | Résultat |
|---|---|
| Date | 27 décembre 2026 |
| Branche | `main` |
| Commit | [`7021b3e`](https://github.com/cnanaj-wq/qlikView-assurance-ci-cd/commit/7021b3ed35dd104ab1d4560bc448660caeccbce8) |
| Build | `build-52124521315-1` |
| Préfixe SHA-256 des sources | `BEF46C826F68` |
| Durée totale | **6 min 11 s** |
| Environnements validés | **4/4** |
| Artefacts générés | **4** |
| Avertissements | **8** |
| Résultat | **Succès jusqu'en PROD** |

### Détail par environnement

| Environnement | Job GitHub | Journal local | ETL | Reporting | DQ | Statut |
|---|---:|---:|---:|---:|---:|---|
| DEV | 1 min 19 s | 51 s | 8,1 s | 8,9 s | 6/6 | ✅ Succès |
| UAT | 1 min 19 s | 50 s | 8,2 s | 8,8 s | 6/6 | ✅ Succès |
| PPROD | 1 min 14 s | 47 s | 8,6 s | 8,8 s | 6/6 | ✅ Succès |
| PROD | 1 min 17 s | 50 s | 8,3 s | 8,9 s | 6/6 | ✅ Succès |

La validation CI a duré 39 secondes et le bilan final 8 secondes.

Le chronomètre GitHub couvre l'ensemble du job. Le journal local couvre une fenêtre plus courte, qui se termine avant l'archivage.

Les colonnes ETL et Reporting isolent les deux rechargements.

> Les durées issues des journaux de la promotion et celles affichées dans la vue Performance présentent des écarts. Les périmètres et les bornes de mesure doivent être rapprochés avant toute comparaison.

### Validation fonctionnelle

| Contrôle | DEV | UAT | PPROD | PROD |
|---|:---:|:---:|:---:|:---:|
| Intégrité des sources | ✅ | ✅ | ✅ | ✅ |
| Rechargement ETL | ✅ | ✅ | ✅ | ✅ |
| Génération des QVD | ✅ | ✅ | ✅ | ✅ |
| Rechargement Reporting | ✅ | ✅ | ✅ | ✅ |
| Volumétrie | ✅ | ✅ | ✅ | ✅ |
| Data Quality | ✅ | ✅ | ✅ | ✅ |
| KPI financiers | ✅ | ✅ | ✅ | ✅ |
| Activation de la version | ✅ | ✅ | ✅ | ✅ |

### Avertissements à traiter

#### Permissions Windows

Quatre avertissements concernent les permissions d'écriture sur les répertoires de livraison.

Les droits effectifs des utilisateurs authentifiés et du SID non résolu doivent être examinés.

#### Compatibilité Node.js

Quatre avertissements concernent l'utilisation de `actions/upload-artifact@v4`.

Une évolution vers une version compatible avec le runtime du runner doit être testée, en vérifiant notamment la disponibilité des journaux après archivage.

---

## 11. Installation et exécution

### Prérequis

- Windows x64.
- QlikView Desktop installé et opérationnel.
- Licence QlikView fonctionnelle pour le compte d'exécution.
- PowerShell.
- GitHub Actions.
- Runner Windows auto-hébergé.
- Compte d'exécution dédié non administrateur.
- Permissions adaptées aux répertoires de livraison.

### Configuration du runner

Labels attendus :

```yaml
runs-on:
  - self-hosted
  - Windows
  - X64
  - qlikview
```

Chemin attendu de l'exécutable QlikView :

```text
C:\Program Files\QlikView\Qv.exe
```

Répertoire de déploiement :

```text
C:\qlikview-assurance-ci-cd\deployments
```

### Variables d'environnement

| Environnement | DEPLOY_ENV | DEPLOY_FOLDER |
|---|---|---|
| Développement | DEV | 01_dev |
| Recette | UAT | 02_uat |
| Préproduction | PPROD | 03_pprod |
| Production | PROD | 04_prod |

Les identités Windows et les chemins configurés dans les workflows doivent être adaptés à la machine cible.

### Lancer une promotion

1. Ouvrir GitHub Actions.
2. Sélectionner [QlikView Promotion](https://github.com/cnanaj-wq/qlikView-assurance-ci-cd/actions/workflows/qlikview-promotion.yml).
3. Cliquer sur `Run workflow`.
4. Sélectionner la branche `main`.
5. Choisir l'environnement final avec le paramètre `jusqua`.
6. Lancer le workflow.

| Valeur | Parcours exécuté |
|---|---|
| DEV | CI → DEV |
| UAT | CI → DEV → UAT |
| PPROD | CI → DEV → UAT → PPROD |
| PROD | CI → DEV → UAT → PPROD → PROD |

Pour un premier essai, sélectionner explicitement DEV. La valeur par défaut du workflow est PROD.

Le déclenchement initial de la promotion est manuel. Les passages entre les environnements sont ensuite automatisés selon les résultats des contrôles et les éventuelles protections GitHub configurées.

### Vérifier les versions actives

Le diagnostic PowerShell suivant permet de consulter les versions disponibles sans modifier les déploiements.

```powershell
$racine = 'C:\qlikview-assurance-ci-cd\deployments'

foreach ($envName in '01_dev','02_uat','03_pprod','04_prod') {

    $path = Join-Path $racine $envName
    $current = Join-Path $path 'CURRENT.txt'

    if (Test-Path -LiteralPath $path) {

        $builds = @(
            Get-ChildItem -LiteralPath $path -Directory |
            Where-Object Name -Match '^build-\d+-\d+$'
        )

        $pending = @(
            Get-ChildItem -LiteralPath $path -Directory -Force |
            Where-Object Name -Like '.pending-build-*'
        )

        [PSCustomObject]@{
            Environnement = $envName
            VersionActive = if (Test-Path -LiteralPath $current) {
                (Get-Content -LiteralPath $current -Raw).Trim()
            } else {
                'Aucune'
            }
            Builds = $builds.Count
            Pending = $pending.Count
        }
    }
}
```

### Consulter les contrôles de production

```powershell
$racine = 'C:\qlikview-assurance-ci-cd\deployments\04_prod'

$version = (
    Get-Content -LiteralPath (
        Join-Path $racine 'CURRENT.txt'
    ) -Raw -ErrorAction Stop
).Trim()

if ($version -notmatch '^build-\d+-\d+$') {
    throw 'Identifiant de build invalide'
}

$dossier = Join-Path $racine $version

Write-Output $version

foreach ($nom in 'deploy.json', 'controles.json') {

    Get-Content -LiteralPath (
        Join-Path $dossier $nom
    ) -Raw -ErrorAction Stop |
        ConvertFrom-Json |
        Format-List
}
```

### Diagnostic d'un incident

En cas d'échec :

1. Identifier le premier job en erreur.
2. Relever l'environnement et le build concernés.
3. Identifier l'application en échec.
4. Consulter le journal de promotion.
5. Examiner les fichiers `*.qvw.log`.
6. Vérifier les résultats des contrôles.
7. Contrôler la version active.
8. Déterminer si une restauration est nécessaire.

Les journaux disponibles sont proposés en artefacts GitHub Actions pendant 15 jours selon la configuration de la promotion.

---

## 12. Évolutions envisagées

### État d'avancement

| Fonctionnalité | Statut |
|---|---|
| Architecture ETL et Reporting | ✅ Réalisé |
| Gestion des versions Git | ✅ Réalisé |
| Intégration continue | ✅ Réalisé |
| Runner Windows auto-hébergé | ✅ Réalisé |
| Promotion multi-environnements | ✅ Réalisé |
| Rechargements automatisés | ✅ Réalisé |
| Contrôles Data Quality | ✅ Réalisé |
| Validation des KPI métier | ✅ Réalisé |
| Contrôle des empreintes SHA-256 | ✅ Réalisé |
| Journalisation des traitements | ✅ Réalisé |
| Gestion des versions actives | ✅ Réalisé |
| Rollback manuel | ✅ Réalisé |
| Mécanisme de rollback automatique | ✅ Réalisé |
| Tableau de bord d'observabilité | ✅ Réalisé sur historique reconstitué |
| Surveillance des performances | ✅ Réalisé sur historique disponible |
| Gouvernance des livraisons | ✅ Réalisé sur historique disponible |
| Durcissement des permissions Windows | ✅ Réalisé |


---

## Auteur

**Cédric NANA**

Consultant Senior BI & Data | Expert Qlik | Data Engineering & Agentic AI



[Portfolio](https://cnanaj-wq.github.io/) · [GitHub](https://github.com/cnanaj-wq)

---

*Projet de démonstration technique réalisé à partir de données synthétiques dans un contexte d'assurance.*
