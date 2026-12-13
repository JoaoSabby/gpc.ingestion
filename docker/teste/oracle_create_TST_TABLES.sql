/*
#' @title Tabelas de dados e mapeamento do teste integrado
#'
#' @description
#' Cria no schema `BDQ` do Oracle de teste as quatro tabelas de dados usadas pelo teste
#' integrado, registra as quatro em `DI_INGEST_MAPPING` e cria os destinos dos scripts de
#' `SandBox/`.
#'
#' @details
#' Executado pelo `docker/teste/preparar_teste.R`, depois do
#' DDL das tabelas de controle em `Sources/`. As tabelas cobrem os dois modos de
#' carga:
#'
#' | Tabela | Código | Lote | Modo | Particularidade |
#' | --- | --- | --- | --- | --- |
#' | `TST_CONTA` | `tstv01` | 1 | `APPEND` | partição mensal por intervalo, subpartição por `HASH`, CHECK de domínio |
#' | `TST_CANAL` | `tstv02` | 2 | `UPSERT` | `VARCHAR2` em caracteres, duas linhas já carregadas |
#' | `TST_BORDA` | `tstv03` | 1 | `UPSERT` | tipos de borda: `BINARY_FLOAT`, `NUMBER` sem precisão, `TIMESTAMP(3)` |
#' | `TST_MOVIMENTO` | `tstv04` | 2 | `APPEND` | `INTEGER`, `TIMESTAMP(6)`, `FLOAT`, `BINARY_DOUBLE`, `CHAR`; mil linhas ou mais por mês |
#'
#' Exclusivo do ambiente de teste.
#'
#' @references
#' Oracle Database VLDB and Partitioning Guide: Interval Partitioning.
#' \url{https://docs.oracle.com/en/database/oracle/oracle-database/19/vldbg/}
#'
#' @md
#'
#' @author
#' {{< include /authors/authors.qmd >}}
*/

-- Tabela mensal: particao por intervalo de DATA_REFERENCIA e subparticao por cliente
CREATE TABLE BDQ.TST_CONTA (
    DATA_REFERENCIA                    DATE               NOT NULL ENABLE VALIDATE,
    SEQUENCIA_CLIENTE                  NUMBER(10)         NOT NULL ENABLE VALIDATE,
    COD_SITUACAO                       VARCHAR2(1 BYTE)   NOT NULL ENABLE VALIDATE,
    VALOR                              NUMBER(12,2),
    DATA_ABERTURA                      DATE,
    CONSTRAINT CK_TST_CONTA_COD_SITUACAO CHECK (COD_SITUACAO IN ('A', 'E')) ENABLE VALIDATE
)
SEGMENT CREATION DEFERRED
TABLESPACE BDQ_001_DUUD
PCTFREE 0 INITRANS 2
NOLOGGING
ROW STORE COMPRESS ADVANCED
PARTITION BY RANGE (DATA_REFERENCIA) INTERVAL (NUMTOYMINTERVAL(1, 'MONTH'))
SUBPARTITION BY HASH (SEQUENCIA_CLIENTE) SUBPARTITIONS 16
(
    PARTITION P_TST_CONTA_DATA_REFERENCIA_LEGACY VALUES LESS THAN (DATE '2026-01-01')
);

-- Indice local da chave primaria da tabela mensal
CREATE UNIQUE INDEX BDQ.PK_TST_CONTA ON BDQ.TST_CONTA (DATA_REFERENCIA, SEQUENCIA_CLIENTE)
LOCAL TABLESPACE BDQ_001_IUUB NOLOGGING;

-- Chave primaria da tabela mensal
ALTER TABLE BDQ.TST_CONTA ADD CONSTRAINT PK_TST_CONTA
PRIMARY KEY (DATA_REFERENCIA, SEQUENCIA_CLIENTE) USING INDEX BDQ.PK_TST_CONTA ENABLE VALIDATE;

-- Tabela de dominio carregada por chave primaria
CREATE TABLE BDQ.TST_CANAL (
    COD_CANAL                          NUMBER(2)          NOT NULL ENABLE VALIDATE,
    DESC_CANAL                         VARCHAR2(20 CHAR)  NOT NULL ENABLE VALIDATE,
    CONSTRAINT CK_TST_CANAL_COD_CANAL CHECK (COD_CANAL BETWEEN 1 AND 99) ENABLE VALIDATE
)
SEGMENT CREATION DEFERRED
TABLESPACE BDQ_001_DUUD
PCTFREE 0 INITRANS 2
LOGGING
PARTITION BY RANGE (COD_CANAL)
(
    PARTITION P_ALL VALUES LESS THAN (MAXVALUE)
);

-- Indice e chave primaria da tabela de dominio
CREATE UNIQUE INDEX BDQ.PK_TST_CANAL ON BDQ.TST_CANAL (COD_CANAL) LOCAL TABLESPACE BDQ_001_IUUB;
ALTER TABLE BDQ.TST_CANAL ADD CONSTRAINT PK_TST_CANAL
PRIMARY KEY (COD_CANAL) USING INDEX BDQ.PK_TST_CANAL ENABLE VALIDATE;

-- Linhas ja existentes, que a carga por chave primaria deve preservar
INSERT INTO BDQ.TST_CANAL (COD_CANAL, DESC_CANAL) VALUES (1, 'Agencia');
INSERT INTO BDQ.TST_CANAL (COD_CANAL, DESC_CANAL) VALUES (2, 'Internet');

-- Tabela com tipos de borda, carregada por chave primaria
CREATE TABLE BDQ.TST_BORDA (
    CHAVE_BF                           BINARY_FLOAT       NOT NULL ENABLE VALIDATE,
    VALOR_N                            NUMBER,
    INSTANTE                           TIMESTAMP(3),
    DATA_D                             DATE,
    TEXTO                              VARCHAR2(4 CHAR),
    TEXTO2                             VARCHAR2(10 CHAR)
)
SEGMENT CREATION DEFERRED
TABLESPACE BDQ_001_DUUD
PCTFREE 0 INITRANS 2
LOGGING
ROW STORE COMPRESS ADVANCED
PARTITION BY RANGE (VALOR_N)
(
    PARTITION P_ALL VALUES LESS THAN (MAXVALUE)
);

-- Indice e chave primaria da tabela de borda
CREATE UNIQUE INDEX BDQ.PK_TST_BORDA ON BDQ.TST_BORDA (CHAVE_BF) TABLESPACE BDQ_001_IUUB;
ALTER TABLE BDQ.TST_BORDA ADD CONSTRAINT PK_TST_BORDA
PRIMARY KEY (CHAVE_BF) USING INDEX BDQ.PK_TST_BORDA ENABLE VALIDATE;

-- Tabela mensal com tipos variados: inteiro, timestamp, float, decimal, double, char e nvarchar
CREATE TABLE BDQ.TST_MOVIMENTO (
    DATA_REFERENCIA                    DATE               NOT NULL ENABLE VALIDATE,
    ID_MOVIMENTO                       INTEGER            NOT NULL ENABLE VALIDATE,
    INSTANTE                           TIMESTAMP(6),
    VALOR_FLOAT                        FLOAT,
    TAXA                               NUMBER(10,4),
    MEDIDA                             BINARY_DOUBLE,
    TIPO                               CHAR(1 BYTE)       NOT NULL ENABLE VALIDATE,
    DESCRICAO                          VARCHAR2(30 CHAR),
    DATA_LANCAMENTO                    DATE,
    CONSTRAINT CK_TST_MOVIMENTO_TIPO CHECK (TIPO IN ('C', 'D')) ENABLE VALIDATE
)
SEGMENT CREATION DEFERRED
TABLESPACE BDQ_001_DUUD
PCTFREE 0 INITRANS 2
NOLOGGING
ROW STORE COMPRESS ADVANCED
PARTITION BY RANGE (DATA_REFERENCIA) INTERVAL (NUMTOYMINTERVAL(1, 'MONTH'))
(
    PARTITION P_TST_MOVIMENTO_DATA_REFERENCIA_LEGACY VALUES LESS THAN (DATE '2026-01-01')
);

-- Indice local e chave primaria da tabela de movimentos
CREATE UNIQUE INDEX BDQ.PK_TST_MOVIMENTO ON BDQ.TST_MOVIMENTO (DATA_REFERENCIA, ID_MOVIMENTO)
LOCAL TABLESPACE BDQ_001_IUUB NOLOGGING;
ALTER TABLE BDQ.TST_MOVIMENTO ADD CONSTRAINT PK_TST_MOVIMENTO
PRIMARY KEY (DATA_REFERENCIA, ID_MOVIMENTO) USING INDEX BDQ.PK_TST_MOVIMENTO ENABLE VALIDATE;

-- Destinos dos testes de SandBox/01_oracle_blob.R e SandBox/05_oraduck_copy.R
CREATE TABLE BDQ.TST_BLOB_DESTINO (
    ID_TESTE                           VARCHAR2(36 BYTE)  NOT NULL ENABLE VALIDATE,
    PAYLOAD                            BLOB
)
TABLESPACE BDQ_001_DUUD;
CREATE TABLE BDQ.TST_COPY_DESTINO (
    ID                                 NUMBER(10),
    NOME                               VARCHAR2(100 BYTE),
    DATA_REFERENCIA                    DATE,
    VALOR                              NUMBER(12,2)
)
TABLESPACE BDQ_001_DUUD;

-- Mapeamento das tabelas do teste
INSERT INTO BDQ.DI_INGEST_MAPPING (TABLE_CODE, TABLE_NAME, BATCH_NUM, LOAD_MODE, LIFECYCLE_STAGE)
VALUES ('tstv01', 'TST_CONTA', 1, 'APPEND', 'QUALIFIED');
INSERT INTO BDQ.DI_INGEST_MAPPING (TABLE_CODE, TABLE_NAME, BATCH_NUM, LOAD_MODE, LIFECYCLE_STAGE)
VALUES ('tstv02', 'TST_CANAL', 2, 'UPSERT', 'QUALIFIED');
INSERT INTO BDQ.DI_INGEST_MAPPING (TABLE_CODE, TABLE_NAME, BATCH_NUM, LOAD_MODE, LIFECYCLE_STAGE)
VALUES ('tstv03', 'TST_BORDA', 1, 'UPSERT', 'QUALIFIED');
INSERT INTO BDQ.DI_INGEST_MAPPING (TABLE_CODE, TABLE_NAME, BATCH_NUM, LOAD_MODE, LIFECYCLE_STAGE)
VALUES ('tstv04', 'TST_MOVIMENTO', 2, 'APPEND', 'QUALIFIED');

COMMIT;
