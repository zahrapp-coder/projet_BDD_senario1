SET DEFINE OFF
CONNECT eshop/Eshop1234@localhost/XEPDB1;

-- =========================================================
-- 1. PASSER UNE COMMANDE COMPLÈTE
-- =========================================================
CREATE OR REPLACE PROCEDURE PASSER_COMMANDE(
    p_idclient     Commandes.IDCLIENT%TYPE,
    p_idemploye    Commandes.IDEMPLOYE%TYPE,
    p_datelivr     Commandes.DATELIVRAISON%TYPE,
    p_alivreravant Commandes.ALIVRERAVANT%TYPE,
    p_idproduit    Produits.IDPRODUIT%TYPE,
    p_quantite     LigneCommandes.QUANTITE%TYPE,
    p_remise       LigneCommandes.REMISE%TYPE
) IS
    v_idcommande Commandes.IDCOMMANDE%TYPE;
    v_idligne    LigneCommandes.IDLIGNECOMMANDE%TYPE;
    v_stock      Produits.UNITESENSTOCK%TYPE;
    v_indispo    Produits.INDISPONIBLE%TYPE;
BEGIN
    SELECT UNITESENSTOCK, INDISPONIBLE INTO v_stock, v_indispo
    FROM Produits WHERE IDPRODUIT = p_idproduit;

    IF v_indispo = 1 THEN
        RAISE_APPLICATION_ERROR(-20001, 'Produit indisponible.');
    END IF;

    IF v_stock < p_quantite THEN
        RAISE_APPLICATION_ERROR(-20002, 'Stock insuffisant.');
    END IF;

    INSERT INTO Commandes (IDCLIENT, IDEMPLOYE, DATECOMMANDE, DATELIVRAISON, ALIVRERAVANT)
    VALUES (p_idclient, p_idemploye, SYSDATE, p_datelivr, p_alivreravant)
    RETURNING IDCOMMANDE INTO v_idcommande;

    SELECT seq_lignecommande.NEXTVAL INTO v_idligne FROM DUAL;

    INSERT INTO LigneCommandes (IDLIGNECOMMANDE, IDCOMMANDE, IDPRODUIT, QUANTITE, REMISE)
    VALUES (v_idligne, v_idcommande, p_idproduit, p_quantite, p_remise);

    UPDATE Produits
    SET UNITESENSTOCK = UNITESENSTOCK - p_quantite
    WHERE IDPRODUIT = p_idproduit;

    COMMIT;
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        RAISE;
END;
/

-- =========================================================
-- 2. ANNULER UNE COMMANDE
-- =========================================================
CREATE OR REPLACE PROCEDURE ANNULER_COMMANDE(
    p_idcommande Commandes.IDCOMMANDE%TYPE
) IS
    CURSOR c_lignes IS
        SELECT IDPRODUIT, QUANTITE, IDLIGNECOMMANDE
        FROM LigneCommandes
        WHERE IDCOMMANDE = p_idcommande;
BEGIN
    FOR ligne IN c_lignes LOOP
        UPDATE Produits
        SET UNITESENSTOCK = UNITESENSTOCK + ligne.QUANTITE
        WHERE IDPRODUIT = ligne.IDPRODUIT;
    END LOOP;

    DELETE FROM LigneCommandes WHERE IDCOMMANDE = p_idcommande;
    DELETE FROM Commandes WHERE IDCOMMANDE = p_idcommande;

    COMMIT;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20003, 'Commande introuvable.');
    WHEN OTHERS THEN
        ROLLBACK;
        RAISE;
END;
/

-- =========================================================
-- 3. RÉAPPROVISIONNER LES PRODUITS
-- =========================================================
CREATE OR REPLACE PROCEDURE REAPPROVISIONNER IS
    CURSOR c_produits IS
        SELECT IDPRODUIT, DESIGNATION, UNITESENSTOCK, NIVEAUREAPPROVISIONNEMENT
        FROM Produits
        WHERE UNITESENSTOCK < NIVEAUREAPPROVISIONNEMENT
          AND INDISPONIBLE = 0;
    v_qte_commander NUMBER;
BEGIN
    FOR p IN c_produits LOOP
        v_qte_commander := (p.NIVEAUREAPPROVISIONNEMENT * 2) - p.UNITESENSTOCK;

        UPDATE Produits
        SET UNITESCOMMANDEES = UNITESCOMMANDEES + v_qte_commander
        WHERE IDPRODUIT = p.IDPRODUIT;

        DBMS_OUTPUT.PUT_LINE('Réappro : ' || p.DESIGNATION ||
                             ' → ' || v_qte_commander || ' unités commandées');
    END LOOP;

    COMMIT;
END;
/

-- =========================================================
-- 4. STATISTIQUES CLIENT
-- =========================================================
CREATE OR REPLACE PROCEDURE STATS_CLIENT(
    p_idclient Clients.IDCLIENT%TYPE,
    p_total    OUT NUMBER,
    p_nbcmds   OUT NUMBER
) IS
BEGIN
    SELECT
        COUNT(DISTINCT c.IDCOMMANDE),
        SUM(lc.QUANTITE * p.PRIXUNITAIRE * (1 - NVL(lc.REMISE, 0) / 100))
    INTO p_nbcmds, p_total
    FROM Commandes c
    JOIN LigneCommandes lc ON c.IDCOMMANDE = lc.IDCOMMANDE
    JOIN Produits p        ON lc.IDPRODUIT = p.IDPRODUIT
    WHERE c.IDCLIENT = p_idclient;

    IF p_total IS NULL THEN
        p_total  := 0;
        p_nbcmds := 0;
    END IF;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        p_total  := 0;
        p_nbcmds := 0;
END;
/

-- =========================================================
-- 5. DÉSACTIVER / RÉACTIVER UN PRODUIT
-- =========================================================
CREATE OR REPLACE PROCEDURE CHANGER_DISPO_PRODUIT(
    p_idproduit    Produits.IDPRODUIT%TYPE,
    p_indisponible Produits.INDISPONIBLE%TYPE
) IS
    v_count NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_count FROM Produits WHERE IDPRODUIT = p_idproduit;

    IF v_count = 0 THEN
        RAISE_APPLICATION_ERROR(-20004, 'Produit introuvable.');
    END IF;

    IF p_indisponible NOT IN (0, 1) THEN
        RAISE_APPLICATION_ERROR(-20005, 'Valeur invalide : 0 ou 1 seulement.');
    END IF;

    UPDATE Produits
    SET INDISPONIBLE = p_indisponible
    WHERE IDPRODUIT = p_idproduit;

    COMMIT;
END;
/

-- =========================================================
-- 6. WRAPPERS → SITE1
-- =========================================================
CREATE OR REPLACE PROCEDURE call_deleteligne_site1(
    p_id LigneCommandes.IDLIGNECOMMANDE%TYPE
) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
BEGIN
    deleteligne@link_site1(p_id);
    COMMIT;
END;
/

CREATE OR REPLACE PROCEDURE call_insertligne_site1(
    a LigneCommandes.IDLIGNECOMMANDE%TYPE,
    b LigneCommandes.IDCOMMANDE%TYPE,
    c LigneCommandes.IDPRODUIT%TYPE,
    d LigneCommandes.QUANTITE%TYPE,
    e LigneCommandes.REMISE%TYPE
) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
BEGIN
    insertligne@link_site1(a, b, c, d, e);
    COMMIT;
END;
/

CREATE OR REPLACE PROCEDURE call_updateligne_site1(
    a LigneCommandes.IDLIGNECOMMANDE%TYPE,
    b LigneCommandes.IDPRODUIT%TYPE,
    c LigneCommandes.QUANTITE%TYPE,
    d LigneCommandes.REMISE%TYPE
) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
BEGIN
    updateligne@link_site1(a, b, c, d);
    COMMIT;
END;
/

-- =========================================================
-- 7. WRAPPERS → SITE2
-- =========================================================
CREATE OR REPLACE PROCEDURE call_deleteligne_site2(
    p_id LigneCommandes.IDLIGNECOMMANDE%TYPE
) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
BEGIN
    deleteligne@link_site2(p_id);
    COMMIT;
END;
/

CREATE OR REPLACE PROCEDURE call_insertligne_site2(
    a LigneCommandes.IDLIGNECOMMANDE%TYPE,
    b LigneCommandes.IDCOMMANDE%TYPE,
    c LigneCommandes.IDPRODUIT%TYPE,
    d LigneCommandes.QUANTITE%TYPE,
    e LigneCommandes.REMISE%TYPE
) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
BEGIN
    insertligne@link_site2(a, b, c, d, e);
    COMMIT;
END;
/

CREATE OR REPLACE PROCEDURE call_updateligne_site2(
    a LigneCommandes.IDLIGNECOMMANDE%TYPE,
    b LigneCommandes.IDPRODUIT%TYPE,
    c LigneCommandes.QUANTITE%TYPE,
    d LigneCommandes.REMISE%TYPE
) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
BEGIN
    updateligne@link_site2(a, b, c, d);
    COMMIT;
END;
/

BEGIN
  DBMS_OUTPUT.PUT_LINE('== GLOBAL PROCEDURES + WRAPPERS SITE1 && SITE2 CREATED ==');
END;
/
