SET DEFINE OFF
CONNECT site1/Site1Pass@localhost/XEPDB1;


-- ============================================================
-- INSERTligne SITE1
-- ============================================================
CREATE OR REPLACE PROCEDURE INSERTligne(
    a LigneCommandes1.IDLIGNECOMMANDE%TYPE,
    b LigneCommandes1.IDCOMMANDE%TYPE,
    c LigneCommandes1.IDPRODUIT%TYPE,
    d LigneCommandes1.QUANTITE%TYPE,
    e LigneCommandes1.REMISE%TYPE
) IS
    nc  INTEGER := 0;
    np  INTEGER := 0;
    n   INTEGER := 0;
    cat NUMBER;
    Rc  Commandes1%ROWTYPE;
    Rp  Produits1%ROWTYPE;
    Rcl Clients1%ROWTYPE;
BEGIN
    -- Vérifier validité pour Site1
    SELECT IDCATEG INTO cat
    FROM Produits@ESHOP
    WHERE IDPRODUIT = c;

    IF NOT (cat = 50 AND d > 100) THEN
        RAISE_APPLICATION_ERROR(-20001,
            'Ligne non valide pour Site1 (cat=' || cat || ', qte=' || d || ')');
    END IF;

    -- Vérifier/insérer Commande parente
    SELECT COUNT(*) INTO nc FROM Commandes1 WHERE IDCOMMANDE = b;
    IF nc = 0 THEN
        SELECT * INTO Rc FROM Commandes@ESHOP WHERE IDCOMMANDE = b;
        SELECT COUNT(*) INTO n FROM Clients1 WHERE IDCLIENT = Rc.IDCLIENT;
        IF n = 0 THEN
            SELECT * INTO Rcl FROM Clients@ESHOP WHERE IDCLIENT = Rc.IDCLIENT;
            INSERT INTO Clients1 VALUES Rcl;
        END IF;
        INSERT INTO Commandes1 VALUES Rc;
    END IF;

    -- Vérifier/insérer Produit
    SELECT COUNT(*) INTO np FROM Produits1 WHERE IDPRODUIT = c;
    IF np = 0 THEN
        SELECT * INTO Rp FROM Produits@ESHOP WHERE IDPRODUIT = c;
        INSERT INTO Produits1 VALUES Rp;
    END IF;

    INSERT INTO LigneCommandes1 VALUES (a, b, c, d, e);
    COMMIT;

EXCEPTION
    WHEN DUP_VAL_ON_INDEX THEN NULL;
    WHEN NO_DATA_FOUND THEN
        ROLLBACK;
        RAISE_APPLICATION_ERROR(-20002, 'Donnée introuvable dans EShop : ' || SQLERRM);
    WHEN OTHERS THEN
        ROLLBACK;
        RAISE;
END;
/

-- ============================================================
-- DELETEligne SITE1
-- ============================================================
CREATE OR REPLACE PROCEDURE DELETEligne(
    a LigneCommandes1.IDLIGNECOMMANDE%TYPE
) IS
    nc   INTEGER := 0;
    ncL  INTEGER := 0;
    idc  Commandes1.IDCOMMANDE%TYPE;
    idp  Produits1.IDPRODUIT%TYPE;
    idcL Clients1.IDCLIENT%TYPE;
BEGIN
    BEGIN
        SELECT IDCOMMANDE, IDPRODUIT INTO idc, idp
        FROM LigneCommandes1 WHERE IDLIGNECOMMANDE = a;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN RETURN;
    END;

    DELETE FROM LigneCommandes1 WHERE IDLIGNECOMMANDE = a;

    SELECT COUNT(*) INTO nc FROM LigneCommandes1 WHERE IDCOMMANDE = idc;
    IF nc = 0 THEN
        SELECT IDCLIENT INTO idcL FROM Commandes1 WHERE IDCOMMANDE = idc;
        DELETE FROM Commandes1 WHERE IDCOMMANDE = idc;
        SELECT COUNT(*) INTO ncL FROM Commandes1 WHERE IDCLIENT = idcL;
        IF ncL = 0 THEN
            DELETE FROM Clients1 WHERE IDCLIENT = idcL;
        END IF;
    END IF;

    SELECT COUNT(*) INTO nc FROM LigneCommandes1 WHERE IDPRODUIT = idp;
    IF nc = 0 THEN
        DELETE FROM Produits1 WHERE IDPRODUIT = idp;
    END IF;

    COMMIT;
EXCEPTION
    WHEN OTHERS THEN ROLLBACK; RAISE;
END;
/

-- ============================================================
-- UPDATEligne SITE1
-- ============================================================
CREATE OR REPLACE PROCEDURE UPDATEligne(
    a LigneCommandes1.IDLIGNECOMMANDE%TYPE,
    b LigneCommandes1.IDPRODUIT%TYPE,
    c LigneCommandes1.QUANTITE%TYPE,
    d LigneCommandes1.REMISE%TYPE
) IS
    n            INTEGER := 0;
    old_idp      LigneCommandes1.IDPRODUIT%TYPE;
    idc_orig     LigneCommandes1.IDCOMMANDE%TYPE;
    new_cat      NUMBER;
    Rp           Produits1%ROWTYPE;
    ligne_existe BOOLEAN := TRUE;
    v_sql        VARCHAR2(500);
BEGIN
    -- Récupérer ancien état
    BEGIN
        SELECT IDPRODUIT, IDCOMMANDE INTO old_idp, idc_orig
        FROM LigneCommandes1 WHERE IDLIGNECOMMANDE = a;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN ligne_existe := FALSE;
    END;

    -- Catégorie du nouveau produit
    SELECT IDCATEG INTO new_cat
    FROM Produits@ESHOP WHERE IDPRODUIT = b;

    IF ligne_existe THEN

        -- CAS 1 : reste valide pour Site1
        IF new_cat = 50 AND c > 100 THEN
            SELECT COUNT(*) INTO n FROM Produits1 WHERE IDPRODUIT = b;
            IF n = 0 THEN
                SELECT * INTO Rp FROM Produits@ESHOP WHERE IDPRODUIT = b;
                INSERT INTO Produits1 VALUES Rp;
            END IF;
            UPDATE LigneCommandes1
            SET IDPRODUIT = b, QUANTITE = c, REMISE = d
            WHERE IDLIGNECOMMANDE = a;
            SELECT COUNT(*) INTO n FROM LigneCommandes1 WHERE IDPRODUIT = old_idp;
            IF n = 0 THEN DELETE FROM Produits1 WHERE IDPRODUIT = old_idp; END IF;

        -- CAS 2 : migre vers Site2
        ELSIF new_cat = 35 AND c > 50 THEN
            DELETEligne(a);
            v_sql := 'BEGIN INSERTligne@SITE2LINK(:1, :2, :3, :4, :5); END;';
            EXECUTE IMMEDIATE v_sql USING a, idc_orig, b, c, d;

        -- CAS 3 : hors site
        ELSE
            DELETEligne(a);
        END IF;

    ELSE
        -- CAS 4 : ligne absente de Site1
        SELECT IDCOMMANDE INTO idc_orig
        FROM LigneCommandes@ESHOP WHERE IDLIGNECOMMANDE = a;

        IF new_cat = 50 AND c > 100 THEN
            INSERTligne(a, idc_orig, b, c, d);
        ELSIF new_cat = 35 AND c > 50 THEN
            v_sql := 'BEGIN INSERTligne@SITE2LINK(:1, :2, :3, :4, :5); END;';
            EXECUTE IMMEDIATE v_sql USING a, idc_orig, b, c, d;
        END IF;
    END IF;

    COMMIT;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        ROLLBACK;
        RAISE_APPLICATION_ERROR(-20002, 'Donnée introuvable dans EShop : ' || SQLERRM);
    WHEN OTHERS THEN
        ROLLBACK;
        RAISE;
END;
/

BEGIN DBMS_OUTPUT.PUT_LINE('== SITE1 PROCEDURES OK =='); END;
/