/*
#' @title Criação da tabela DI_INGEST_AUDIT
#'
#' @description
#' Cria no schema `BDQ` a tabela das pendências de auditoria: uma linha por linha do
#' arquivo da entrega com apontamento, com o registro bruto e os apontamentos numerados
#' em JSON.
#'
#' @details
#' Script de instalação, executado uma vez fora do pipeline. Ordem: tabela, índices e
#' constraints sobre os índices. `AUDIT_CONTENT` é `BLOB` com `CHECK (IS JSON)`. A tabela
#' é gravada pela `PublishAudit()`.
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
CREATE TABLE BDQ.DI_INGEST_AUDIT (
  ID_DI_INGEST_RUN                     VARCHAR2(36 BYTE)   NOT NULL ENABLE VALIDATE,
  ID_DI_INGEST_MANIFEST                VARCHAR2(36 BYTE)   NOT NULL ENABLE VALIDATE,
  LINE_NUMBER                          NUMBER(10,0)        NOT NULL ENABLE VALIDATE,
  AUDIT_CONTENT                        BLOB                NOT NULL ENABLE VALIDATE,
  -- Linha 0 = cabecalho (EXTRA_COLUMN)
  CONSTRAINT CK_DI_INGEST_AUDIT_LINE_NUMBER CHECK (LINE_NUMBER >= 0) ENABLE VALIDATE,
  CONSTRAINT CK_DI_INGEST_AUDIT_AUDIT_CONTENT CHECK (AUDIT_CONTENT IS JSON) ENABLE VALIDATE
)
SEGMENT CREATION DEFERRED
ORGANIZATION HEAP
TABLESPACE BDQ_001_DUUD
PCTFREE 0
INITRANS 1
LOGGING
ROW STORE COMPRESS ADVANCED
LOB (AUDIT_CONTENT) STORE AS SECUREFILE (ENABLE STORAGE IN ROW COMPRESS HIGH DEDUPLICATE)
NOPARALLEL;

CREATE UNIQUE INDEX BDQ.PK_DI_INGEST_AUDIT ON BDQ.DI_INGEST_AUDIT (
  ID_DI_INGEST_RUN, ID_DI_INGEST_MANIFEST, LINE_NUMBER
)
TABLESPACE BDQ_001_IUUB PCTFREE 0 INITRANS 2 LOGGING NOPARALLEL COMPRESS ADVANCED HIGH;

ALTER TABLE BDQ.DI_INGEST_AUDIT ADD (
  CONSTRAINT PK_DI_INGEST_AUDIT PRIMARY KEY (
    ID_DI_INGEST_RUN, ID_DI_INGEST_MANIFEST, LINE_NUMBER
  ) USING INDEX BDQ.PK_DI_INGEST_AUDIT ENABLE VALIDATE,
  CONSTRAINT FK_DI_INGEST_AUDIT_ID_DI_INGEST_MANIFEST
    FOREIGN KEY (ID_DI_INGEST_RUN, ID_DI_INGEST_MANIFEST)
    REFERENCES BDQ.DI_INGEST_MANIFEST (ID_DI_INGEST_RUN, ID_DI_INGEST_MANIFEST) ENABLE VALIDATE
);
