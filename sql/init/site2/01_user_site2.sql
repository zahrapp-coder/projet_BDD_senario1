-- ============================================================
-- SITE 2 DATABASE
-- ============================================================

ALTER SESSION SET CONTAINER = XEPDB1;

-- Supprimer user
DECLARE
  v_count NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_count FROM dba_users WHERE username = 'SITE2';
  IF v_count > 0 THEN
    EXECUTE IMMEDIATE 'DROP USER site2 CASCADE';
  END IF;
END;
/

-- Créer user
CREATE USER site2 IDENTIFIED BY "Site2Pass"
  DEFAULT TABLESPACE USERS
  QUOTA UNLIMITED ON USERS;

-- Privilèges
GRANT CONNECT, RESOURCE TO site2;
GRANT CREATE SESSION, CREATE TABLE, CREATE SEQUENCE,
      CREATE PROCEDURE, CREATE TRIGGER, CREATE VIEW,
      CREATE DATABASE LINK TO site2;

GRANT UNLIMITED TABLESPACE TO site2;

-- Accès à DBMS_LOCK et DBMS_SESSION pour le sleep
GRANT EXECUTE ON DBMS_LOCK TO site2;

BEGIN
  DBMS_OUTPUT.PUT_LINE('== SITE2 USER CREATED ==');
END;
/
