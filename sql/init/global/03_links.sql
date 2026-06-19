SET DEFINE OFF
CONNECT eshop/Eshop1234@localhost/XEPDB1;

-- ============================================================
-- Lien global → site1
-- ============================================================
CREATE DATABASE LINK link_site1
    CONNECT TO site1 IDENTIFIED BY "Site1Pass"
    USING '(DESCRIPTION=
              (ADDRESS=(PROTOCOL=TCP)(HOST=oracle-site1)(PORT=1521))
              (CONNECT_DATA=(SERVICE_NAME=XEPDB1)))';

CREATE OR REPLACE SYNONYM site1_insertligne  FOR insertligne@link_site1;
CREATE OR REPLACE SYNONYM site1_deleteligne  FOR deleteligne@link_site1;
CREATE OR REPLACE SYNONYM site1_updateligne  FOR updateligne@link_site1;

-- ============================================================
-- Lien global → site2
-- ============================================================
CREATE DATABASE LINK link_site2
    CONNECT TO site2 IDENTIFIED BY "Site2Pass"
    USING '(DESCRIPTION=
              (ADDRESS=(PROTOCOL=TCP)(HOST=oracle-site2)(PORT=1521))
              (CONNECT_DATA=(SERVICE_NAME=XEPDB1)))';

CREATE OR REPLACE SYNONYM site2_insertligne  FOR insertligne@link_site2;
CREATE OR REPLACE SYNONYM site2_deleteligne  FOR deleteligne@link_site2;
CREATE OR REPLACE SYNONYM site2_updateligne  FOR updateligne@link_site2;

BEGIN
  DBMS_OUTPUT.PUT_LINE('== DB LINKS GLOBAL->SITE1 + GLOBAL->SITE2 CREATED ==');
END;
/
