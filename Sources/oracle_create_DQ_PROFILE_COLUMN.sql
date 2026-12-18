/*
#' @title Criação da tabela DQ_PROFILE_COLUMN
#'
#' @description
#' Cria no schema da conexão o perfil de dados por coluna: a assinatura de cada coluna de
#' uma tabela no mês, depois da carga. A tabela é do domínio de qualidade (DQ) e não
#' depende da ingestão: a chave é `DATA_REFERENCIA`, `TABLE_NAME` e `COLUMN_NAME`, e
#' `ID_DI_INGEST_RUN` existe só para lineage (NULL quando o perfil não vem de uma
#' ingestão).
#'
#' @details
#' Script de instalação, executado uma vez fora do pipeline. Ordem: tabela, índices e
#' constraints sobre os índices; depois da `DQ_PROFILE_TABLE`. Uma partição por mês (intervalo mensal sobre
#' `DATA_REFERENCIA`). As visões `VW_DQ_PROFILE_COLUMN_*` por `PROFILE_TYPE` ficam em
#' `oracle_create_DQ_PROFILE_COLUMN_VIEWS.sql`.
#'
#' Ficam fora do perfil a `DATA_REFERENCIA` e as colunas da tabela de origem com
#' annotation `ID` ou `HASH`. `PROFILE_TYPE`, nesta precedência: annotation `PROFILE`
#' na coluna de origem (valor `CONTINUOUS`, `ENUM`, `BINARY`, `DATE` ou `NONE`) >
#' CHECK com lista `IN` > dados (`BINARY` quando os dois distintos são um dos pares S/N, Y/N
#' ou 0/1; `ENUM` até `enum_max_distinct`, no máximo 2048). Texto livre = `NONE`. A
#' origem fica em `PROFILE_TYPE_SOURCE` (`ANNOTATION`, `CHECK` ou `INFERRED`).
#'
#' Colunas fixas = núcleo do dicionário (`NUM_NULLS` e `NUM_DISTINCT` da partição); o
#' `NUM_ROWS` fica na mãe, `DQ_PROFILE_TABLE`. `PROFILE_CONTENT` (`BLOB`, JSON estrito, sem chave repetida) segue o
#' contrato `contract_DQ_PROFILE_COLUMN_PROFILE_CONTENT.json` (meta-contrato v2 da Predictive
#' Factory; o conteúdo é validado pelo `payload_schema`, JSON Schema 2020-12):
#' nó `oracle` (demais estatísticas do dicionário) e nó `computed` (só o que o Oracle não
#' calcula; existe só em `CONTINUOUS` e `DATE`). Cada métrica em um nó só.
#'
#' @references
#' Abedjan, Z.; Golab, L.; Naumann, F. (2015). Profiling relational data: a survey. The
#' VLDB Journal, 24(4), 557-581. https://doi.org/10.1007/s00778-015-0389-y
#'
#' ISO 8000-8:2015. Data quality, Part 8: Information and data quality: Concepts and
#' measuring.
#'
#' Oracle (2024). SQL Tuning Guide 19c: Histograms.
#' https://docs.oracle.com/en/database/oracle/oracle-database/19/tgsql/histograms.html
#'
#' @md
#'
#' @author
#' {{< include /authors/authors.qmd >}}
*/

-- ============================================================================
-- DQ_PROFILE_COLUMN: assinatura de cada coluna de tabela no mes; lineage pelo ID_DI_INGEST_RUN
-- ============================================================================
CREATE TABLE DQ_PROFILE_COLUMN (
  DATA_REFERENCIA                      DATE                NOT NULL ENABLE VALIDATE,
  TABLE_NAME                           VARCHAR2(128 BYTE)  NOT NULL ENABLE VALIDATE,
  COLUMN_NAME                          VARCHAR2(128 BYTE)  NOT NULL ENABLE VALIDATE,
  COLUMN_TYPE                          VARCHAR2(128 BYTE)  NOT NULL ENABLE VALIDATE,
  PROFILE_TYPE                         VARCHAR2(10 BYTE)   NOT NULL ENABLE VALIDATE,
  PROFILE_TYPE_SOURCE                  VARCHAR2(10 BYTE)   NOT NULL ENABLE VALIDATE,
  QTD_NULL                             NUMBER(12)          NOT NULL ENABLE VALIDATE,
  NULL_PERCENTAGE                      NUMBER(18,6)        NOT NULL ENABLE VALIDATE,
  QTD_DISTINCT                         NUMBER(12)          NOT NULL ENABLE VALIDATE,
  ID_DI_INGEST_RUN                     VARCHAR2(36 BYTE)   DEFAULT NULL ANNOTATIONS (ID),
  PROFILE_CONTENT                      BLOB                NOT NULL ENABLE VALIDATE,
  CONSTRAINT CK_DQ_PROFILE_COLUMN_DATA_REFERENCIA
    CHECK (DATA_REFERENCIA = TRUNC(DATA_REFERENCIA, 'MM')) ENABLE VALIDATE,
  CONSTRAINT CK_DQ_PROFILE_COLUMN_PROFILE_TYPE
    CHECK (PROFILE_TYPE IN ('CONTINUOUS', 'ENUM', 'BINARY', 'DATE', 'NONE')) ENABLE VALIDATE,
  CONSTRAINT CK_DQ_PROFILE_COLUMN_PROFILE_TYPE_SOURCE
    CHECK (PROFILE_TYPE_SOURCE IN ('ANNOTATION', 'CHECK', 'INFERRED')) ENABLE VALIDATE,
  CONSTRAINT CK_DQ_PROFILE_COLUMN_QTD_NULL CHECK (
    QTD_NULL >= 0
    AND QTD_DISTINCT >= 0
    AND NULL_PERCENTAGE BETWEEN 0 AND 100
    AND (PROFILE_TYPE <> 'BINARY' OR QTD_DISTINCT <= 2)
  ) ENABLE VALIDATE,
  -- JSON estrito, sem chave repetida; o no computed so em CONTINUOUS e DATE, frequencias so em ENUM e BINARY
  CONSTRAINT CK_DQ_PROFILE_COLUMN_PROFILE_CONTENT CHECK (
    PROFILE_CONTENT IS JSON STRICT WITH UNIQUE KEYS
    AND JSON_EXISTS(PROFILE_CONTENT FORMAT JSON, '$.schema_version')
    AND JSON_EXISTS(PROFILE_CONTENT FORMAT JSON, '$.oracle')
    AND (
      (PROFILE_TYPE = 'CONTINUOUS' AND JSON_EXISTS(PROFILE_CONTENT FORMAT JSON, '$.computed.continuous'))
      OR (PROFILE_TYPE = 'DATE' AND JSON_EXISTS(PROFILE_CONTENT FORMAT JSON, '$.computed.date'))
      OR (PROFILE_TYPE IN ('ENUM', 'BINARY')
        AND JSON_EXISTS(PROFILE_CONTENT FORMAT JSON, '$.oracle.frequencies')
        AND NOT JSON_EXISTS(PROFILE_CONTENT FORMAT JSON, '$.computed'))
      OR (PROFILE_TYPE = 'NONE' AND NOT JSON_EXISTS(PROFILE_CONTENT FORMAT JSON, '$.computed'))
    )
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
LOB (PROFILE_CONTENT) STORE AS SECUREFILE (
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
INDEXING ON
PARTITION BY RANGE (DATA_REFERENCIA) INTERVAL (NUMTOYMINTERVAL(1, 'MONTH'))
(PARTITION P_DQ_PROFILE_COLUMN_DATA_REFERENCIA_LEGACY VALUES LESS THAN (DATE '2000-01-01'))
CLUSTERING BY LINEAR ORDER (TABLE_NAME, COLUMN_NAME)
  YES ON LOAD YES ON DATA MOVEMENT WITHOUT MATERIALIZED ZONEMAP
NOCACHE
RESULT_CACHE (MODE DEFAULT)
NOPARALLEL
NOROWDEPENDENCIES
DISABLE ROW MOVEMENT;

CREATE UNIQUE INDEX PK_DQ_PROFILE_COLUMN
ON DQ_PROFILE_COLUMN (DATA_REFERENCIA, TABLE_NAME, COLUMN_NAME)
LOCAL
TABLESPACE BDQ_001_IUUB PCTFREE 0 INITRANS 2 LOGGING NOPARALLEL COMPRESS ADVANCED HIGH;

ALTER TABLE DQ_PROFILE_COLUMN ADD (
  CONSTRAINT PK_DQ_PROFILE_COLUMN PRIMARY KEY (DATA_REFERENCIA, TABLE_NAME, COLUMN_NAME)
    USING INDEX PK_DQ_PROFILE_COLUMN ENABLE VALIDATE,
  CONSTRAINT FK_DQ_PROFILE_COLUMN_DQ_PROFILE_TABLE FOREIGN KEY (DATA_REFERENCIA, TABLE_NAME)
    REFERENCES DQ_PROFILE_TABLE (DATA_REFERENCIA, TABLE_NAME) ENABLE VALIDATE,
  CONSTRAINT FK_DQ_PROFILE_COLUMN_ID_DI_INGEST_RUN FOREIGN KEY (ID_DI_INGEST_RUN)
    REFERENCES DI_INGEST_RUN (ID_DI_INGEST_RUN) ENABLE VALIDATE
);
