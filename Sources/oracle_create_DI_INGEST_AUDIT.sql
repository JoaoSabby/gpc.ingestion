/*
#' @title Criação da tabela DI_INGEST_AUDIT
#'
#' @description
#' Cria no schema da conexão a tabela das pendências de auditoria: uma linha por linha do
#' arquivo do mês com apontamento; a reexecução do mês substitui a auditoria, com o registro bruto e os apontamentos numerados
#' em JSON.
#'
#' @details
#' Script de instalação, executado uma vez fora do pipeline. Ordem: tabela, índices,
#' constraints sobre os índices. Sem partição (só exceções, pouco volume);
#' clustering na ordem da chave.
#'
#' `AUDIT_CONTENT` (`BLOB`, JSON estrito, sem chave repetida) segue o contrato
#' `contract_DI_INGEST_AUDIT_AUDIT_CONTENT.json` (meta-contrato v2 da Predictive
#' Factory; o conteúdo é validado pelo `payload_schema`, JSON Schema 2020-12).
#'
#' @references
#' Oracle (2024). JSON Developer's Guide 19c.
#' https://docs.oracle.com/en/database/oracle/oracle-database/19/adjsn/
#'
#' DAMA International (2017). DAMA-DMBOK, 2nd ed., cap. 13 (Data Quality). Technics
#' Publications.
#'
#' @md
#'
#' @author
#' {{< include /authors/authors.qmd >}}
*/

-- ============================================================================
-- DI_INGEST_AUDIT: pendencias de auditoria por linha do arquivo da entrega (JSON)
-- ============================================================================
CREATE TABLE DI_INGEST_AUDIT (
  DATA_REFERENCIA                      DATE                NOT NULL ENABLE VALIDATE,
  TABLE_NAME                           VARCHAR2(128 BYTE)  NOT NULL ENABLE VALIDATE,
  ID_DI_INGEST_MANIFEST                NUMBER(9)           NOT NULL ENABLE VALIDATE ANNOTATIONS (ID),
  LINE_NUMBER                          NUMBER(12)          NOT NULL ENABLE VALIDATE,
  AUDIT_CONTENT                        BLOB                NOT NULL ENABLE VALIDATE,
  -- Linha 0 = cabecalho (EXTRA_COLUMN)
  CONSTRAINT CK_DI_INGEST_AUDIT_LINE_NUMBER
    CHECK (LINE_NUMBER >= 0) ENABLE VALIDATE,
  CONSTRAINT CK_DI_INGEST_AUDIT_AUDIT_CONTENT
    CHECK (AUDIT_CONTENT IS JSON STRICT WITH UNIQUE KEYS) ENABLE VALIDATE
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
LOB (AUDIT_CONTENT) STORE AS SECUREFILE (
  TABLESPACE BDQ_001_DUUD
  ENABLE STORAGE IN ROW
  RETENTION AUTO
  DEDUPLICATE
  COMPRESS HIGH
  DECRYPT
  NOCACHE
  LOGGING
)
READ WRITE
CLUSTERING BY LINEAR ORDER (DATA_REFERENCIA, TABLE_NAME, LINE_NUMBER)
  YES ON LOAD YES ON DATA MOVEMENT WITHOUT MATERIALIZED ZONEMAP
NOCACHE
RESULT_CACHE (MODE DEFAULT)
NOPARALLEL
NOROWDEPENDENCIES
DISABLE ROW MOVEMENT;

CREATE UNIQUE INDEX PK_DI_INGEST_AUDIT
ON DI_INGEST_AUDIT (DATA_REFERENCIA, TABLE_NAME, LINE_NUMBER)
TABLESPACE BDQ_001_IUUB PCTFREE 0 INITRANS 2 LOGGING NOPARALLEL COMPRESS ADVANCED HIGH;

ALTER TABLE DI_INGEST_AUDIT ADD (
  CONSTRAINT PK_DI_INGEST_AUDIT PRIMARY KEY (DATA_REFERENCIA, TABLE_NAME, LINE_NUMBER)
    USING INDEX PK_DI_INGEST_AUDIT ENABLE VALIDATE,
  CONSTRAINT FK_DI_INGEST_AUDIT_ID_DI_INGEST_MANIFEST FOREIGN KEY (ID_DI_INGEST_MANIFEST)
    REFERENCES DI_INGEST_MANIFEST (ID_DI_INGEST_MANIFEST) ENABLE VALIDATE
);
