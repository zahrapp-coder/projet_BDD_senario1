SET DEFINE OFF
-- ============================================================
-- SITE 2 — TABLES (Fragment R2 : idcateg=35 AND quantite>50)
-- ============================================================
CONNECT site2/Site2Pass@localhost/XEPDB1;

-- Attendre que la BDD globale soit prête
EXEC DBMS_SESSION.SLEEP(60);

-- Lien vers la base globale
CREATE DATABASE LINK EShop
    CONNECT TO eshop IDENTIFIED BY "Eshop1234"
    USING '(DESCRIPTION=
              (ADDRESS=(PROTOCOL=TCP)(HOST=oracle-global)(PORT=1521))
              (CONNECT_DATA=(SERVICE_NAME=XEPDB1)))';

-- ============================================================
-- CRÉATION DES FRAGMENTS (R2 : idcateg=35 AND quantite>50)
-- ============================================================
CREATE TABLE produits2 AS
    SELECT DISTINCT p.*
    FROM Produits@EShop p, LigneCommandes@EShop lc
    WHERE p.IDPRODUIT = lc.IDPRODUIT
      AND p.IDCATEG = 35
      AND lc.QUANTITE > 50;

CREATE TABLE lignecommandes2 AS
    SELECT * FROM LigneCommandes@EShop
    WHERE IDPRODUIT IN (SELECT IDPRODUIT FROM produits2)
      AND QUANTITE > 50;

CREATE TABLE commandes2 AS
    SELECT DISTINCT * FROM Commandes@EShop
    WHERE IDCOMMANDE IN (SELECT IDCOMMANDE FROM lignecommandes2);

CREATE TABLE clients2 AS
    SELECT DISTINCT * FROM Clients@EShop
    WHERE IDCLIENT IN (SELECT IDCLIENT FROM commandes2);

-- ============================================================
-- CLÉS PRIMAIRES
-- ============================================================
ALTER TABLE clients2        ADD CONSTRAINT pk_c2_1 PRIMARY KEY (IDCLIENT);
ALTER TABLE commandes2      ADD CONSTRAINT pk_c2_2 PRIMARY KEY (IDCOMMANDE);
ALTER TABLE lignecommandes2 ADD CONSTRAINT pk_c2_3 PRIMARY KEY (IDLIGNECOMMANDE);
ALTER TABLE produits2       ADD CONSTRAINT pk_c2_4 PRIMARY KEY (IDPRODUIT);

-- ============================================================
-- CLÉS ÉTRANGÈRES
-- ============================================================
ALTER TABLE commandes2 ADD CONSTRAINT fk_c2_1
    FOREIGN KEY (IDCLIENT) REFERENCES clients2(IDCLIENT) ON DELETE CASCADE;

ALTER TABLE lignecommandes2 ADD CONSTRAINT fk_c2_2
    FOREIGN KEY (IDCOMMANDE) REFERENCES commandes2(IDCOMMANDE) ON DELETE CASCADE;

ALTER TABLE lignecommandes2 ADD CONSTRAINT fk_c2_3
    FOREIGN KEY (IDPRODUIT) REFERENCES produits2(IDPRODUIT) ON DELETE CASCADE;

BEGIN
  DBMS_OUTPUT.PUT_LINE('== SITE2 TABLES CREATED ==');
END;
/
