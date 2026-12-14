/*
#' @title Criação das tabelas ERR$ do DML Error Logging
#'
#' @description
#' Cria no schema `BDQ` as tabelas `ERR$_<TABELA>` do DML Error Logging, uma por tabela
#' do `DI_INGEST_MAPPING` que existe no schema e ainda não tem a sua.
#'
#' @details
#' Script de instalação, executado uma vez fora do pipeline e de novo quando o mapping
#' ganhar tabela. As tabelas são criadas por `DBMS_ERRLOG.CREATE_ERROR_LOG`, com o nome
#' padrão (até 25 caracteres do nome da tabela), e comprimidas como toda tabela do
#' schema.
#'
#' São usadas pelo `LOG ERRORS` do INSERT e do MERGE como rede de segurança: linha
#' gravada na `ERR$` desfaz a carga.
#'
#' @references
#' Oracle (2024). Database PL/SQL Packages and Types Reference 19c: DBMS_ERRLOG.
#' https://docs.oracle.com/en/database/oracle/oracle-database/19/arpls/DBMS_ERRLOG.html
#'
#' @md
#'
#' @author
#' {{< include /authors/authors.qmd >}}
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
