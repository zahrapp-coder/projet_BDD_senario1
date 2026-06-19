# Base de Données Distribuée E-Shop — Architecture Oracle/Docker

Projet de mise en œuvre d'une base de données Oracle distribuée avec fragmentation horizontale, synchronisation automatique par triggers et procédures stockées, orchestrée via Docker.

**Réalisé par :** Zahra Ait Baali & Nassima Boujabale
**Encadré par :** M. Bahaj
**Établissement :** FST Settat / UHP

---

## 📋 Table des matières

- [Contexte et objectifs](#contexte-et-objectifs)
- [Architecture du projet](#architecture-du-projet)
- [Prérequis](#prérequis)
- [Installation et lancement](#installation-et-lancement)
- [Configuration réseau](#configuration-réseau)
- [Création des utilisateurs](#création-des-utilisateurs)
- [Database Links](#database-links)
- [Fragmentation horizontale](#fragmentation-horizontale)
- [Procédures stockées](#procédures-stockées)
- [Synchronisation par triggers](#synchronisation-par-triggers)
- [Optimisation des requêtes](#optimisation-des-requêtes)
- [Monitoring et maintenance](#monitoring-et-maintenance)
- [Tests](#tests)
- [Structure du dépôt](#structure-du-dépôt)

---

## Contexte et objectifs

Gestion distribuée des données d'un système **E-Shop**, avec répartition des données sur plusieurs sites Oracle.

Objectifs :
- Mettre en œuvre une **fragmentation horizontale**
- Assurer la **synchronisation entre sites**
- Maintenir l'**intégrité référentielle**
- Optimiser les **performances des requêtes**

---

## Architecture du projet

Le système repose sur **3 conteneurs Oracle XE** communiquant via un réseau Docker dédié :

```
                        ┌─────────────────────┐
                        │    oracle-global     │
                        │   (Base EShop —      │
                        │   source de vérité)   │
                        │   172.20.0.10:1521    │
                        └──────────┬───────────┘
                       db_link_site1│  │db_link_site2
                                    │  │
                  ┌─────────────────┘  └─────────────────┐
                  ▼                                       ▼
        ┌──────────────────┐                   ┌──────────────────┐
        │   oracle-site1    │ ◄── Site1Link ──► │   oracle-site2    │
        │  Fragment R1 :     │                   │  Fragment R2 :     │
        │  IDCATEG=50        │                   │  IDCATEG=35        │
        │  QUANTITE>100      │                   │  QUANTITE>50       │
        │  172.20.0.11:1521  │                   │  172.20.0.12:1521  │
        └──────────────────┘                   └──────────────────┘
```

| Conteneur | Image | IP | Port hôte | Rôle |
|---|---|---|---|---|
| `oracle-global` | gvenzl/oracle-xe | 172.20.0.10 | 1522 | Base globale — source unique de vérité |
| `oracle-site1` | gvenzl/oracle-xe | 172.20.0.11 | 1524 | Fragment Site 1 |
| `oracle-site2` | gvenzl/oracle-xe | 172.20.0.12 | 1526 | Fragment Site 2 |

---

## Prérequis

- Docker et Docker Compose installés
- Au moins **6 Go de RAM** disponibles (chaque conteneur Oracle XE consomme ~1.5-2 Go)
- Client SQL (`sqlplus`, SQL Developer, ou DBeaver)

---

## Installation et lancement

```bash
# Cloner le dépôt
git clone <url-du-depot>
cd <nom-du-depot>

# Lancer les 3 conteneurs
docker compose up -d

# Vérifier l'état des conteneurs
docker compose ps
```

⚠️ Le démarrage initial d'Oracle XE prend **3 à 5 minutes** par conteneur (initialisation + exécution des scripts SQL d'init). Le `oracle-global` doit être à l'état `healthy` avant que `oracle-site1` et `oracle-site2` ne démarrent (géré automatiquement via `depends_on` + `healthcheck`).

```bash
# Suivre les logs en cas de problème
docker logs -f oracle-global
docker logs -f oracle-site1
docker logs -f oracle-site2
```

---

## Configuration réseau

Les 3 conteneurs communiquent via un réseau Docker bridge dédié avec IPs statiques :

| Service | IP fixe | Port conteneur | Port hôte |
|---|---|---|---|
| oracle-global | 172.20.0.10 | 1521 | 1522 |
| oracle-site1 | 172.20.0.11 | 1521 | 1524 |
| oracle-site2 | 172.20.0.12 | 1521 | 1526 |

**Subnet :** `172.20.0.0/16`

### Tests de connectivité

```bash
# Depuis l'intérieur d'un conteneur (sqlplus, car ping n'est pas disponible)
sqlplus system/123@172.20.0.11:1521/XEPDB1
sqlplus system/123@172.20.0.12:1521/XEPDB1
```

```sql
-- Une fois connecté, test simple
SELECT 1 FROM DUAL;
```

---

## Création des utilisateurs

Sur chaque site, un utilisateur métier est créé avec les privilèges nécessaires aux database links, procédures et triggers :

```sql
CREATE USER site1 IDENTIFIED BY "Site1Pass"
  DEFAULT TABLESPACE USERS
  QUOTA UNLIMITED ON USERS;

GRANT CONNECT, RESOURCE TO site1;
GRANT CREATE SESSION, CREATE TABLE, CREATE SEQUENCE,
      CREATE PROCEDURE, CREATE TRIGGER, CREATE VIEW,
      CREATE DATABASE LINK TO site1;
GRANT UNLIMITED TABLESPACE TO site1;
```

| Site | Utilisateur | Mot de passe |
|---|---|---|
| Global | `eshop` | `Eshop1234` |
| Site 1 | `site1` | `Site1Pass` |
| Site 2 | `site2` | `Site2Pass` |

---

## Database Links

Chaque site est relié aux autres via des **database links** Oracle, permettant des requêtes transparentes entre conteneurs.

```
oracle-global → oracle-site1   (db_link_site1)
oracle-global → oracle-site2   (db_link_site2)
oracle-site1  → oracle-global  (EShop)
oracle-site1  → oracle-site2   (Site2Link)
oracle-site2  → oracle-global  (EShop)
oracle-site2  → oracle-site1   (Site1Link)
```

Exemple de création (depuis site1 vers global) :

```sql
CREATE DATABASE LINK EShop
    CONNECT TO eshop IDENTIFIED BY "Eshop1234"
    USING '(DESCRIPTION=
              (ADDRESS=(PROTOCOL=TCP)(HOST=oracle-global)(PORT=1521))
              (CONNECT_DATA=(SERVICE_NAME=XEPDB1)))';
```

Test de validité d'un lien :

```sql
SELECT * FROM DUAL@EShop;
-- Doit retourner X
```

---

## Fragmentation horizontale

Les données sont réparties entre les deux sites distants selon des critères métiers :

| Site | Critère de fragmentation | Tables fragmentées |
|---|---|---|
| **Site 1** | `IDCATEG = 50` et `QUANTITE > 100` | Clients1, Commandes1, Produits1, LigneCommandes1 |
| **Site 2** | `IDCATEG = 35` et `QUANTITE > 50` | Clients2, Commandes2, Produits2, LigneCommandes2 |

Les fragments sont créés à partir de la base globale via les database links :

```sql
CREATE TABLE produits1 AS
    SELECT DISTINCT p.*
    FROM Produits@EShop p, LigneCommandes@EShop lc
    WHERE p.IDPRODUIT = lc.IDPRODUIT
      AND p.IDCATEG = 50
      AND lc.QUANTITE > 100;
```

Les contraintes de clé primaire et de clé étrangère (avec `ON DELETE CASCADE`) sont ensuite appliquées sur chaque fragment pour garantir l'intégrité référentielle locale.

---

## Procédures stockées

Trois procédures encapsulent la logique de synchronisation distribuée :

| Procédure | Rôle |
|---|---|
| `INSERTLIGNE` | Vérifie l'existence du client, de la commande et du produit ; les insère depuis la base globale si absents ; insère la ligne de commande |
| `UPDATELIGNE` | Met à jour une ligne de commande existante, gère les migrations entre sites si les critères de fragmentation changent |
| `DELETELIGNE` | Supprime une ligne de commande et nettoie les enregistrements orphelins associés |

Exemple d'appel :

```sql
BEGIN
    INSERTLIGNE(
        seq_lignecommande.NEXTVAL@EShop,
        3,    -- IDCOMMANDE
        8,    -- IDPRODUIT
        110,  -- QUANTITE
        0.10  -- REMISE
    );
END;
/
```

---

## Synchronisation par triggers

Trois triggers assurent la propagation automatique des modifications de la base globale vers les fragments concernés :

| Trigger | Événement | Action |
|---|---|---|
| `SYC_INSERT_LIGNE` | `AFTER INSERT` sur LIGNECOMMANDES (global) | Propage l'insertion vers le site concerné |
| `SYC_UPDATE_LIGNE` | `AFTER UPDATE` sur LIGNECOMMANDES (global) | Propage la modification vers le site concerné |
| `SYC_DELETE_LIGNE` | `AFTER DELETE` sur LIGNECOMMANDES (global) | Propage la suppression vers le site concerné |

**Bénéfices :**
- Cohérence des données entre les 3 sites
- Synchronisation transparente pour l'application cliente

---

## Optimisation des requêtes

### Problèmes observés (avant optimisation)
- Full Table Scan sur les tables volumineuses
- Hash Join coûteux lors des jointures Commandes/Clients
- Tri important sur les requêtes filtrées par date

### Index créés

```sql
CREATE INDEX idx_cmd_date        ON Commandes(DATECOMMANDE);
CREATE INDEX idx_cmd_idclient    ON Commandes(IDCLIENT);
CREATE INDEX idx_cmd_date_client ON Commandes(DATECOMMANDE, IDCLIENT);
```

### Méthode de comparaison avant/après

```sql
-- Désactiver temporairement pour mesurer l'état "avant"
ALTER INDEX idx_cmd_date INVISIBLE;
-- Lancer la requête, noter le coût (consistent gets)

-- Réactiver pour mesurer l'état "après"
ALTER INDEX idx_cmd_date VISIBLE;
-- Relancer la même requête, comparer le coût
```

**Résultat :** réduction significative du coût d'exécution sur les requêtes filtrées par date et par client.

---

## Monitoring et maintenance

### Table de logs de performance

```sql
CREATE TABLE PERF_LOG (
    ID          NUMBER GENERATED ALWAYS AS IDENTITY,
    OPERATION   VARCHAR2(100),
    DUREE_MS    NUMBER,
    NB_LIGNES   NUMBER,
    SITE        VARCHAR2(20),
    LOG_DATE    DATE DEFAULT SYSDATE
);
```

La procédure `MONITOR_PERF` mesure, depuis chaque site, le temps d'accès et le volume de données sur les tables locales et distantes (via database link), et enregistre les résultats dans `PERF_LOG`.

```sql
SET SERVEROUTPUT ON;
EXEC MONITOR_PERF;

SELECT OPERATION, DUREE_MS, NB_LIGNES, SITE
FROM PERF_LOG
ORDER BY SITE, OPERATION;
```

### Vues système utiles

```sql
-- Database links actifs
SELECT DB_LINK, USERNAME, HOST FROM USER_DB_LINKS;

-- État des index
SELECT INDEX_NAME, TABLE_NAME, STATUS, VISIBILITY
FROM DBA_INDEXES WHERE OWNER = 'ESHOP';

-- Transactions distribuées bloquées (doit être vide)
SELECT * FROM DBA_2PC_PENDING;
```

### Maintenance périodique

```sql
EXEC DBMS_STATS.GATHER_TABLE_STATS('ESHOP', 'COMMANDES');
EXEC DBMS_STATS.GATHER_TABLE_STATS('ESHOP', 'CLIENTS');
EXEC DBMS_STATS.GATHER_TABLE_STATS('ESHOP', 'PRODUITS');
EXEC DBMS_STATS.GATHER_TABLE_STATS('ESHOP', 'LIGNECOMMANDES');
```

---

## Tests

Le fichier [`tests_complets_bdd_distribuee.sql`](./tests_complets_bdd_distribuee.sql) regroupe l'ensemble des scénarios de validation, organisés en 4 parties :

| Partie | Connexion | Contenu |
|---|---|---|
| 1 | `eshop@oracle-global` | Connectivité, fragments, triggers INSERT/UPDATE/DELETE, intégrité référentielle, monitoring, EXPLAIN PLAN |
| 2 | `site1@oracle-site1` | Procédures stockées (INSERT/UPDATE/DELETE), monitoring local |
| 3 | `site2@oracle-site2` | Procédures stockées (INSERT/UPDATE/DELETE), monitoring local |
| 4 | `system@oracle-global` | Vues système, statistiques, maintenance des index |

### Lancer les tests

```bash
sqlplus eshop/Eshop1234@172.20.0.10:1521/XEPDB1 @tests_complets_bdd_distribuee.sql
```

---

## Structure du dépôt

```
.
├── docker-compose.yml
├── README.md
├── sql/
│   ├── init/
│   │   ├── global/         # Scripts d'initialisation oracle-global
│   │   ├── site1/          # Scripts d'initialisation oracle-site1
│   │   └── site2/          # Scripts d'initialisation oracle-site2
│   └── insertions/         # Scripts de peuplement (clients, commandes, produits...)
├── tests_complets_bdd_distribuee.sql
└── docs/
    └── presentation.pptx
```

---

## Auteurs

- **Zahra Ait Baali** — FST Settat / UHP
- **Nassima Boujabale** — FST Settat / UHP

**Encadrant :** M. Bahaj