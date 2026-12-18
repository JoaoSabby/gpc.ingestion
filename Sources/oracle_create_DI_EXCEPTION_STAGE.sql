/*
#' @title Criação da tabela DI_EXCEPTION_STAGE
#'
#' @description
#' Cria no schema da conexão a tabela de exceções das constraints da _STAGE, no formato da
#' `utlexcpt.sql`, que recebe o `ROWID` das linhas que violam cada constraint habilitada
#' com `EXCEPTIONS INTO`.
#'
#' @details
#' Script de instalação, executado uma vez fora do pipeline. A tabela é exclusiva do
#' processo e é esvaziada (`TRUNCATE`) a cada validação.
#'
#' @references
#' Oracle (2024). Database SQL Language Reference 19c: constraint (exceptions_clause).
#' https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/constraint.html
#'
#' @md
#'
#' @author
#' {{< include /authors/authors.qmd >}}
*/

-- ============================================================================
-- DI_EXCEPTION_STAGE: violacoes do ENABLE ... EXCEPTIONS INTO na _STAGE; TRUNCATE a cada
-- validacao
-- ============================================================================
CREATE TABLE DI_EXCEPTION_STAGE (
  ROW_ID                               ROWID               DEFAULT NULL,
  OWNER                                VARCHAR2(128 BYTE)  DEFAULT NULL,
  TABLE_NAME                           VARCHAR2(128 BYTE)  DEFAULT NULL,
  CONSTRAINT                           VARCHAR2(128 BYTE)  DEFAULT NULL
)
SEGMENT CREATION DEFERRED
ORGANIZATION HEAP
TABLESPACE BDQ_001_DUUD
PCTFREE 0
INITRANS 1
STORAGE (
  BUFFER_POOL DEFAULT
  FLASH_CACHE DEFAULT
  CELL_FLASH_CACHE DEFAULT
)
LOGGING
ROW STORE COMPRESS ADVANCED
NO INMEMORY
READ WRITE
NOCACHE
RESULT_CACHE (MODE DEFAULT)
NOPARALLEL
NOROWDEPENDENCIES
DISABLE ROW MOVEMENT;
