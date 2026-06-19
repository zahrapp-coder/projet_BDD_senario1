-- ============================================================
-- GLOBAL DATABASE — ESHOP
-- ============================================================

ALTER SESSION SET CONTAINER = XEPDB1;

-- Supprimer user s'il existe
DECLARE
  v_count NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_count FROM dba_users WHERE username = 'ESHOP';
  IF v_count > 0 THEN
    EXECUTE IMMEDIATE 'DROP USER eshop CASCADE';
  END IF;
END;
/

-- Créer user
CREATE USER eshop IDENTIFIED BY "Eshop1234"
  DEFAULT TABLESPACE USERS
  QUOTA UNLIMITED ON USERS;

-- Privilèges complets
GRANT CONNECT, RESOURCE TO eshop;
GRANT CREATE SESSION, CREATE TABLE, CREATE SEQUENCE,
      CREATE PROCEDURE, CREATE TRIGGER, CREATE VIEW,
      CREATE SYNONYM, CREATE DATABASE LINK TO eshop;
GRANT UNLIMITED TABLESPACE TO eshop;

-- Accès à DBMS_LOCK (pour SLEEP si nécessaire)
GRANT EXECUTE ON DBMS_LOCK TO eshop;

BEGIN
  DBMS_OUTPUT.PUT_LINE('== GLOBAL USER CREATED ==');
END;
/
