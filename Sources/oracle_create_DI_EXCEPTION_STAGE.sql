/*
#' @title Criação da tabela DI_EXCEPTION_STAGE
#'
#' @description
#' Cria no schema `BDQ` a tabela de exceções das constraints da _STAGE, no formato da
#' `utlexpt1.sql`, que recebe o `ROWID` das linhas que violam cada constraint habilitada
#' com `EXCEPTIONS INTO`.
#'
#' @details
#' Script de instalação, executado uma vez fora do pipeline. Ordem: tabela, índices e
#' constraints sobre os índices. A tabela é exclusiva do processo e é esvaziada a cada
#' validação pelo template `oracle_enable_TABLE_STAGE_CONSTRAINT.sql`.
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
-- DI_EXCEPTION_STAGE: violacoes do ENABLE ... EXCEPTIONS INTO na _STAGE (formato do
-- utlexpt1.sql); exclusiva do processo, TRUNCATE no inicio de cada tabela
-- ============================================================================
CREATE TABLE BDQ.DI_EXCEPTION_STAGE (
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
LOGGING
ROW STORE COMPRESS ADVANCED
NOPARALLEL;
