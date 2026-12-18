/*
#' @title Criação da tabela DI_INGEST_RUN
#'
#' @description
#' Cria no schema da conexão a tabela de execuções: um registro por execução da
#' `IngestCurrent()` ou da `IngestBackup()`, só com inclusão. O UUID da execução é a única
#' chave UUID do projeto; as demais chaves são `NUMBER(9)`.
#'
#' @details
#' Script de instalação, executado uma vez fora do pipeline. Ordem: tabela, índices,
#' constraints sobre os índices.
#'
#' @references
#' Davis, K.; Peabody, B.; Leach, P. (2024). RFC 9562: Universally Unique IDentifiers
#' (UUIDs). https://www.rfc-editor.org/rfc/rfc9562
#'
#' @md
#'
#' @author
#' {{< include /authors/authors.qmd >}}
*/

-- ============================================================================
-- DI_INGEST_RUN: um registro por execucao da IngestCurrent ou da IngestBackup; so inclusao
-- ============================================================================
CREATE TABLE DI_INGEST_RUN (
  DATA_REFERENCIA                      DATE                NOT NULL ENABLE VALIDATE,
  ID_DI_INGEST_RUN                     VARCHAR2(36 BYTE)   NOT NULL ENABLE VALIDATE ANNOTATIONS (ID),
  SOURCE_KIND                          VARCHAR2(7 BYTE)    NOT NULL ENABLE VALIDATE,
  RUN_REASON                           VARCHAR2(30 BYTE)   NOT NULL ENABLE VALIDATE,
  CREATED_AT                           DATE                DEFAULT SYSDATE NOT NULL ENABLE VALIDATE,
  REASON_TEXT                          VARCHAR2(4000 BYTE) DEFAULT NULL,
  CONSTRAINT CK_DI_INGEST_RUN_ID_DI_INGEST_RUN CHECK (
    REGEXP_LIKE(ID_DI_INGEST_RUN, '^[0-9a-f]{8}-[0-9a-f]{4}-7[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')
  ) ENABLE VALIDATE,
  CONSTRAINT CK_DI_INGEST_RUN_DATA_REFERENCIA
    CHECK (DATA_REFERENCIA = TRUNC(DATA_REFERENCIA, 'MM')) ENABLE VALIDATE,
  CONSTRAINT CK_DI_INGEST_RUN_SOURCE_KIND
    CHECK (SOURCE_KIND IN ('CURRENT', 'BACKUP')) ENABLE VALIDATE,
  CONSTRAINT CK_DI_INGEST_RUN_RUN_REASON CHECK (RUN_REASON IN (
    'NEW_MONTH', 'HISTORY_LOAD', 'SOURCE_CORRECTED', 'LOAD_DEFECT', 'LAYOUT_CHANGED',
    'AUDIT_REQUEST'
  )) ENABLE VALIDATE,
  CONSTRAINT CK_DI_INGEST_RUN_REASON_TEXT CHECK (
    RUN_REASON IN ('NEW_MONTH', 'HISTORY_LOAD') OR REASON_TEXT IS NOT NULL
  ) ENABLE VALIDATE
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
CLUSTERING BY LINEAR ORDER (DATA_REFERENCIA)
  YES ON LOAD YES ON DATA MOVEMENT WITHOUT MATERIALIZED ZONEMAP
NOCACHE
RESULT_CACHE (MODE DEFAULT)
NOPARALLEL
NOROWDEPENDENCIES
DISABLE ROW MOVEMENT;

CREATE UNIQUE INDEX PK_DI_INGEST_RUN
ON DI_INGEST_RUN (ID_DI_INGEST_RUN)
TABLESPACE BDQ_001_IUUB PCTFREE 0 INITRANS 2 LOGGING NOPARALLEL NOCOMPRESS;

ALTER TABLE DI_INGEST_RUN ADD (
  CONSTRAINT PK_DI_INGEST_RUN PRIMARY KEY (ID_DI_INGEST_RUN)
    USING INDEX PK_DI_INGEST_RUN ENABLE VALIDATE
);
