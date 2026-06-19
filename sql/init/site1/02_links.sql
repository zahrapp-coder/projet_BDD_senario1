SET DEFINE OFF
-- ============================================================
-- SITE 1 — DB LINK vers la base globale
-- ============================================================
CONNECT site1/Site1Pass@localhost/XEPDB1;

CREATE DATABASE LINK EShop
    CONNECT TO eshop IDENTIFIED BY "Eshop1234"
    USING '(DESCRIPTION=
              (ADDRESS=(PROTOCOL=TCP)(HOST=oracle-global)(PORT=1521))
              (CONNECT_DATA=(SERVICE_NAME=XEPDB1)))';
              -- Lien vers Site1
BEGIN
  EXECUTE IMMEDIATE '
    CREATE DATABASE LINK Site1Link
    CONNECT TO site1 IDENTIFIED BY "Site1Pass"
    USING ''(DESCRIPTION=(ADDRESS=(PROTOCOL=TCP)(HOST=oracle-site1)(PORT=1521))
             (CONNECT_DATA=(SERVICE_NAME=XEPDB1)))''';
EXCEPTION WHEN OTHERS THEN
  IF SQLCODE != -2011 THEN RAISE; END IF;
END;

BEGIN
  DBMS_OUTPUT.PUT_LINE('== SITE1 DB LINK CREATED ==');
END;
/
