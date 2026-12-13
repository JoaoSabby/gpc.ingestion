/*
Tabelas ERR$_<TABELA> do DML Error Logging no schema BDQ, uma por tabela do DI_INGEST_MAPPING.
Script de instalacao, executado uma vez fora do pipeline e de novo quando o mapping ganhar
tabela. Usadas pelo LOG ERRORS do INSERT e do MERGE como rede de seguranca: linha gravada na
ERR$ desfaz a carga.
*/

DECLARE
  v_n_table NUMBER;
BEGIN
  -- Uma ERR$ por tabela do mapping que existe no BDQ e ainda nao tem a sua
  FOR v_mapping IN (
    SELECT m.TABLE_NAME, 'ERR$_' || SUBSTR(m.TABLE_NAME, 1, 25) AS ERROR_TABLE
    FROM BDQ.DI_INGEST_MAPPING m
    WHERE EXISTS (
      SELECT 1 FROM ALL_TABLES t WHERE t.OWNER = 'BDQ' AND t.TABLE_NAME = m.TABLE_NAME
    )
    ORDER BY m.TABLE_NAME
  ) LOOP
    SELECT COUNT(*) INTO v_n_table
    FROM ALL_TABLES
    WHERE OWNER = 'BDQ' AND TABLE_NAME = v_mapping.ERROR_TABLE;
    IF v_n_table = 0 THEN
      -- Cria a ERR$ com o nome padrao do DBMS_ERRLOG
      DBMS_ERRLOG.CREATE_ERROR_LOG(
        dml_table_name => 'BDQ.' || v_mapping.TABLE_NAME,
        err_log_table_owner => 'BDQ'
      );
      -- Comprime a ERR$, como toda tabela do schema
      EXECUTE IMMEDIATE 'ALTER TABLE BDQ.' || v_mapping.ERROR_TABLE
        || ' ROW STORE COMPRESS ADVANCED';
    END IF;
  END LOOP;
END;
/
