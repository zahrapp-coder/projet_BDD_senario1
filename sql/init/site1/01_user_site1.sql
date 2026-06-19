-- ============================================================
-- SITE 1 DATABASE
-- ============================================================

ALTER SESSION SET CONTAINER = XEPDB1;

-- Supprimer user s'il existe
DECLARE
  v_count NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_count FROM dba_users WHERE username = 'SITE1';
  IF v_count > 0 THEN
    EXECUTE IMMEDIATE 'DROP USER site1 CASCADE';
  END IF;
END;
/

-- Créer user
CREATE USER site1 IDENTIFIED BY "Site1Pass"
  DEFAULT TABLESPACE USERS
  QUOTA UNLIMITED ON USERS;

-- Privilèges
GRANT CONNECT, RESOURCE TO site1;
GRANT CREATE SESSION, CREATE TABLE, CREATE SEQUENCE,
      CREATE PROCEDURE, CREATE TRIGGER, CREATE VIEW,
      CREATE DATABASE LINK TO site1;

GRANT UNLIMITED TABLESPACE TO site1;

-- Accès à DBMS_LOCK pour le sleep
GRANT EXECUTE ON DBMS_LOCK TO site1;

BEGIN
  DBMS_OUTPUT.PUT_LINE('== SITE1 USER CREATED ==');
END;
/
