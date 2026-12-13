/*
Tabela DI_EXCEPTION_STAGE no schema BDQ. Script de instalacao, executado uma vez fora do pipeline.
Ordem: tabela, indices, constraints sobre os indices.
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
