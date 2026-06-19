SET DEFINE OFF
CONNECT eshop/Eshop1234@localhost/XEPDB1;

-- ============================================================
-- TRIGGER SYC_INSERT_LIGNE
-- Route les INSERT vers Site1 (idcateg=50, quantite>100)
--                          ou Site2 (idcateg=35, quantite>50)
-- ============================================================
CREATE OR REPLACE TRIGGER SYC_INSERT_LIGNE
BEFORE INSERT ON LigneCommandes
FOR EACH ROW
DECLARE
    Cat Categorie.IDCATEG%TYPE;
BEGIN
    SELECT IDCATEG INTO Cat
    FROM Produits
    WHERE IDPRODUIT = :NEW.IDPRODUIT;

    IF (Cat = 50 AND :NEW.QUANTITE > 100) THEN
        call_insertligne_site1(
            :NEW.IDLIGNECOMMANDE,
            :NEW.IDCOMMANDE,
            :NEW.IDPRODUIT,
            :NEW.QUANTITE,
            :NEW.REMISE
        );
    ELSIF (Cat = 35 AND :NEW.QUANTITE > 50) THEN
        call_insertligne_site2(
            :NEW.IDLIGNECOMMANDE,
            :NEW.IDCOMMANDE,
            :NEW.IDPRODUIT,
            :NEW.QUANTITE,
            :NEW.REMISE
        );
    END IF;
END;
/

-- ============================================================
-- TRIGGER SYC_DELETE_LIGNE
-- Route les DELETE vers Site1 ou Site2 selon la ligne supprimée
-- ============================================================
CREATE OR REPLACE TRIGGER SYC_DELETE_LIGNE
BEFORE DELETE ON LigneCommandes
FOR EACH ROW
DECLARE
    Cat Categorie.IDCATEG%TYPE;
BEGIN
    SELECT IDCATEG INTO Cat
    FROM Produits
    WHERE IDPRODUIT = :OLD.IDPRODUIT;

    IF (Cat = 50 AND :OLD.QUANTITE > 100) THEN
        call_deleteligne_site1(:OLD.IDLIGNECOMMANDE);
    ELSIF (Cat = 35 AND :OLD.QUANTITE > 50) THEN
        call_deleteligne_site2(:OLD.IDLIGNECOMMANDE);
    END IF;
END;
/

-- ============================================================
-- TRIGGER SYC_UPDATE_LIGNE
-- Route les UPDATE vers Site1, Site2, ou bascule entre les deux
-- selon les anciennes et nouvelles valeurs
-- ============================================================
CREATE OR REPLACE TRIGGER SYC_UPDATE_LIGNE
BEFORE UPDATE ON LigneCommandes
FOR EACH ROW
DECLARE
    OCat Produits.IDCATEG%TYPE;
    NCat Produits.IDCATEG%TYPE;
    -- Drapeaux indiquant si OLD/NEW appartiennent à chaque site
    old_in_s1 BOOLEAN;
    old_in_s2 BOOLEAN;
    new_in_s1 BOOLEAN;
    new_in_s2 BOOLEAN;
BEGIN
    SELECT IDCATEG INTO OCat FROM Produits WHERE IDPRODUIT = :OLD.IDPRODUIT;
    SELECT IDCATEG INTO NCat FROM Produits WHERE IDPRODUIT = :NEW.IDPRODUIT;

    old_in_s1 := (OCat = 50 AND :OLD.QUANTITE > 100);
    old_in_s2 := (OCat = 35 AND :OLD.QUANTITE > 50);
    new_in_s1 := (NCat = 50 AND :NEW.QUANTITE > 100);
    new_in_s2 := (NCat = 35 AND :NEW.QUANTITE > 50);

    -- ── SITE 1 ──────────────────────────────────────────────
    IF old_in_s1 THEN
        IF new_in_s1 THEN
            -- Reste dans Site1 → UPDATE
            call_updateligne_site1(
                :NEW.IDLIGNECOMMANDE,
                :NEW.IDPRODUIT,
                :NEW.QUANTITE,
                :NEW.REMISE
            );
        ELSE
            -- Quitte Site1 → DELETE
            call_deleteligne_site1(:OLD.IDLIGNECOMMANDE);
        END IF;
    ELSIF new_in_s1 THEN
        -- Entre dans Site1 → INSERT
        call_insertligne_site1(
            :NEW.IDLIGNECOMMANDE,
            :NEW.IDCOMMANDE,
            :NEW.IDPRODUIT,
            :NEW.QUANTITE,
            :NEW.REMISE
        );
    END IF;

    -- ── SITE 2 ──────────────────────────────────────────────
    IF old_in_s2 THEN
        IF new_in_s2 THEN
            -- Reste dans Site2 → UPDATE
            call_updateligne_site2(
                :NEW.IDLIGNECOMMANDE,
                :NEW.IDPRODUIT,
                :NEW.QUANTITE,
                :NEW.REMISE
            );
        ELSE
            -- Quitte Site2 → DELETE
            call_deleteligne_site2(:OLD.IDLIGNECOMMANDE);
        END IF;
    ELSIF new_in_s2 THEN
        -- Entre dans Site2 → INSERT
        call_insertligne_site2(
            :NEW.IDLIGNECOMMANDE,
            :NEW.IDCOMMANDE,
            :NEW.IDPRODUIT,
            :NEW.QUANTITE,
            :NEW.REMISE
        );
    END IF;
END;
/

BEGIN
  DBMS_OUTPUT.PUT_LINE('== TRIGGERS SYC INSERT/DELETE/UPDATE CREATED (SITE1 + SITE2) ==');
END;
/
