SET DEFINE OFF
-- ============================================================
-- SITE 2 — PROCÉDURES STOCKÉES
-- ============================================================
CONNECT site2/Site2Pass@localhost/XEPDB1;

-- ============================================================
-- PROCEDURE INSERTligne (Site2)
-- Insère une ligne de commande en respectant les FK
-- ============================================================
CREATE OR REPLACE PROCEDURE INSERTligne(
    a LigneCommandes2.IDLIGNECOMMANDE%TYPE,
    b LigneCommandes2.IDCOMMANDE%TYPE,
    c LigneCommandes2.IDPRODUIT%TYPE,
    d LigneCommandes2.QUANTITE%TYPE,
    e LigneCommandes2.REMISE%TYPE
) IS
    nc  INTEGER;
    np  INTEGER;
    n   INTEGER;
    Rc  Commandes2%ROWTYPE;
    Rp  Produits2%ROWTYPE;
    Rcl Clients2%ROWTYPE;
BEGIN
    -- Vérifier/insérer la commande parente
    SELECT COUNT(*) INTO nc FROM Commandes2 WHERE IDCOMMANDE = b;
    IF (nc = 0) THEN
        SELECT * INTO Rc FROM Commandes@EShop WHERE IDCOMMANDE = b;

        -- Vérifier/insérer le client lié à cette commande
        SELECT COUNT(*) INTO n FROM Clients2 WHERE IDCLIENT = Rc.IDCLIENT;
        IF (n = 0) THEN
            SELECT * INTO Rcl FROM Clients@EShop WHERE IDCLIENT = Rc.IDCLIENT;
            INSERT INTO Clients2 VALUES Rcl;
        END IF;

        INSERT INTO Commandes2 VALUES Rc;
    END IF;

    -- Vérifier/insérer le produit
    SELECT COUNT(*) INTO np FROM Produits2 WHERE IDPRODUIT = c;
    IF (np = 0) THEN
        SELECT * INTO Rp FROM Produits@EShop WHERE IDPRODUIT = c;
        INSERT INTO Produits2 VALUES Rp;
    END IF;

    -- Insérer la ligne de commande
    INSERT INTO LigneCommandes2 VALUES (a, b, c, d, e);
END;
/

-- ============================================================
-- PROCEDURE DELETEligne (Site2)
-- Supprime une ligne de commande + nettoyage en cascade
-- ============================================================
CREATE OR REPLACE PROCEDURE DELETEligne(
    a LigneCommandes2.IDLIGNECOMMANDE%TYPE
) IS
    nc   INTEGER;
    ncL  INTEGER;
    idc  Commandes2.IDCOMMANDE%TYPE;
    idp  Produits2.IDPRODUIT%TYPE;
    idcL Clients2.IDCLIENT%TYPE;
BEGIN
    -- Récupérer les références avant suppression
    SELECT IDCOMMANDE, IDPRODUIT INTO idc, idp
    FROM LigneCommandes2
    WHERE IDLIGNECOMMANDE = a;

    DELETE FROM LigneCommandes2 WHERE IDLIGNECOMMANDE = a;

    -- Supprimer la commande si plus aucune ligne
    SELECT COUNT(*) INTO nc FROM LigneCommandes2 WHERE IDCOMMANDE = idc;
    IF (nc = 0) THEN
        SELECT IDCLIENT INTO idcL FROM Commandes2 WHERE IDCOMMANDE = idc;
        DELETE FROM Commandes2 WHERE IDCOMMANDE = idc;

        -- Supprimer le client si plus aucune commande
        SELECT COUNT(*) INTO ncL FROM Commandes2 WHERE IDCLIENT = idcL;
        IF (ncL = 0) THEN
            DELETE FROM Clients2 WHERE IDCLIENT = idcL;
        END IF;
    END IF;

    -- Supprimer le produit si plus aucune ligne
    SELECT COUNT(*) INTO nc FROM LigneCommandes2 WHERE IDPRODUIT = idp;
    IF (nc = 0) THEN
        DELETE FROM Produits2 WHERE IDPRODUIT = idp;
    END IF;
END;
/

-- ============================================================
-- PROCEDURE UPDATEligne (Site2)
-- Met à jour idproduit, quantite, remise d'une ligne
-- ============================================================
CREATE OR REPLACE PROCEDURE UPDATEligne(
    a LigneCommandes2.IDLIGNECOMMANDE%TYPE,
    b LigneCommandes2.IDPRODUIT%TYPE,
    c LigneCommandes2.QUANTITE%TYPE,
    d LigneCommandes2.REMISE%TYPE
) IS
    n  INTEGER;
    x  INTEGER;
    Rp Produits2%ROWTYPE;
BEGIN
    -- Récupérer l'ancien produit
    SELECT IDPRODUIT INTO x FROM LigneCommandes2 WHERE IDLIGNECOMMANDE = a;

    -- Vérifier/insérer le nouveau produit si différent
    SELECT COUNT(*) INTO n FROM Produits2 WHERE IDPRODUIT = b;
    IF (n = 0) THEN
        SELECT * INTO Rp FROM Produits@EShop WHERE IDPRODUIT = b;
        INSERT INTO Produits2 VALUES Rp;
    END IF;

    -- Mise à jour
    UPDATE LigneCommandes2
    SET IDPRODUIT = b, QUANTITE = c, REMISE = d
    WHERE IDLIGNECOMMANDE = a;

    -- Nettoyer l'ancien produit si plus utilisé
    SELECT COUNT(*) INTO n FROM LigneCommandes2 WHERE IDPRODUIT = x;
    IF (n = 0) THEN
        DELETE FROM Produits2 WHERE IDPRODUIT = x;
    END IF;
END;
/

BEGIN
  DBMS_OUTPUT.PUT_LINE('== SITE2 PROCEDURES CREATED ==');
END;
/
