/*
#' @title Criação das visões da DQ_PROFILE_COLUMN por PROFILE_TYPE
#'
#' @description
#' Cria no schema da conexão uma visão por `PROFILE_TYPE` (`CONTINUOUS`, `ENUM`,
#' `BINARY` e `DATE`), que abre o `PROFILE_CONTENT` em colunas com `JSON_TABLE`. `NONE`
#' não tem visão: só tem as colunas fixas.
#'
#' @details
#' Script de instalação, executado depois do `oracle_create_DQ_PROFILE_COLUMN.sql`.
#' `ENUM` e `BINARY` têm uma linha por valor, com o percentual calculado sobre
#' `DQ_PROFILE_TABLE.NUM_ROWS`. Em `DATE`, a contagem por hora e as sentinelas ficam só no JSON.
#'
#' @references
#' Oracle (2024). JSON Developer's Guide 19c: SQL/JSON Function JSON_TABLE.
#' https://docs.oracle.com/en/database/oracle/oracle-database/19/adjsn/function-JSON_TABLE.html
#'
#' @md
#'
#' @author
#' {{< include /authors/authors.qmd >}}
*/

-- ============================================================================
-- VW_DQ_PROFILE_COLUMN_CONTINUOUS: estatisticas das colunas CONTINUOUS
-- ============================================================================
CREATE OR REPLACE VIEW VW_DQ_PROFILE_COLUMN_CONTINUOUS AS
SELECT
  p.DATA_REFERENCIA,
  p.TABLE_NAME,
  p.COLUMN_NAME,
  p.COLUMN_TYPE,
  t.NUM_ROWS,
  p.QTD_NULL,
  p.NULL_PERCENTAGE,
  p.QTD_DISTINCT,
  j.MIN_VALUE,
  j.MAX_VALUE,
  j.AVG_VALUE,
  j.STD_VALUE,
  j.Q01_VALUE,
  j.Q05_VALUE,
  j.Q25_VALUE,
  j.Q50_VALUE,
  j.Q75_VALUE,
  j.Q95_VALUE,
  j.Q99_VALUE,
  j.QTD_ZEROS,
  j.QTD_NEGATIVE,
  j.TUKEY_LOWER_FENCE,
  j.TUKEY_UPPER_FENCE,
  j.QTD_OUTLIERS,
  j.LAST_ANALYZED,
  p.ID_DI_INGEST_RUN
FROM DQ_PROFILE_COLUMN p,
  DQ_PROFILE_TABLE t,
  JSON_TABLE(p.PROFILE_CONTENT FORMAT JSON, '$' COLUMNS (
    MIN_VALUE                          NUMBER(18,6)        PATH '$.oracle.low_value',
    MAX_VALUE                          NUMBER(18,6)        PATH '$.oracle.high_value',
    AVG_VALUE                          NUMBER(18,6)        PATH '$.computed.continuous.mean',
    STD_VALUE                          NUMBER(18,6)        PATH '$.computed.continuous.std',
    Q01_VALUE                          NUMBER(18,6)        PATH '$.computed.continuous.q01',
    Q05_VALUE                          NUMBER(18,6)        PATH '$.computed.continuous.q05',
    Q25_VALUE                          NUMBER(18,6)        PATH '$.computed.continuous.q25',
    Q50_VALUE                          NUMBER(18,6)        PATH '$.computed.continuous.q50',
    Q75_VALUE                          NUMBER(18,6)        PATH '$.computed.continuous.q75',
    Q95_VALUE                          NUMBER(18,6)        PATH '$.computed.continuous.q95',
    Q99_VALUE                          NUMBER(18,6)        PATH '$.computed.continuous.q99',
    QTD_ZEROS                          NUMBER(12)          PATH '$.computed.continuous.qtd_zeros',
    QTD_NEGATIVE                       NUMBER(12)          PATH '$.computed.continuous.qtd_negative',
    TUKEY_LOWER_FENCE                  NUMBER(18,6)        PATH '$.computed.continuous.tukey_lower_fence',
    TUKEY_UPPER_FENCE                  NUMBER(18,6)        PATH '$.computed.continuous.tukey_upper_fence',
    QTD_OUTLIERS                       NUMBER(12)          PATH '$.computed.continuous.qtd_outliers',
    LAST_ANALYZED                      TIMESTAMP(6)        PATH '$.oracle.last_analyzed'
  )) j
WHERE t.DATA_REFERENCIA = p.DATA_REFERENCIA
  AND t.TABLE_NAME = p.TABLE_NAME
  AND p.PROFILE_TYPE = 'CONTINUOUS';

-- ============================================================================
-- VW_DQ_PROFILE_COLUMN_ENUM: uma linha por categoria das colunas ENUM
-- ============================================================================
CREATE OR REPLACE VIEW VW_DQ_PROFILE_COLUMN_ENUM AS
SELECT
  p.DATA_REFERENCIA,
  p.TABLE_NAME,
  p.COLUMN_NAME,
  p.COLUMN_TYPE,
  t.NUM_ROWS,
  p.QTD_NULL,
  p.NULL_PERCENTAGE,
  p.QTD_DISTINCT,
  j.CATEGORY_VALUE,
  j.CATEGORY_COUNT,
  ROUND(j.CATEGORY_COUNT / t.NUM_ROWS * 100, 6) AS CATEGORY_PERCENTAGE,
  j.LAST_ANALYZED,
  p.ID_DI_INGEST_RUN
FROM DQ_PROFILE_COLUMN p,
  DQ_PROFILE_TABLE t,
  JSON_TABLE(p.PROFILE_CONTENT FORMAT JSON, '$' COLUMNS (
    LAST_ANALYZED                      TIMESTAMP(6)        PATH '$.oracle.last_analyzed',
    NESTED PATH '$.oracle.frequencies[*]' COLUMNS (
      CATEGORY_VALUE                   VARCHAR2(4000 BYTE) PATH '$.value',
      CATEGORY_COUNT                   NUMBER(12)          PATH '$.count'
    )
  )) j
WHERE t.DATA_REFERENCIA = p.DATA_REFERENCIA
  AND t.TABLE_NAME = p.TABLE_NAME
  AND p.PROFILE_TYPE = 'ENUM';

-- ============================================================================
-- VW_DQ_PROFILE_COLUMN_BINARY: uma linha por valor das colunas BINARY
-- ============================================================================
CREATE OR REPLACE VIEW VW_DQ_PROFILE_COLUMN_BINARY AS
SELECT
  p.DATA_REFERENCIA,
  p.TABLE_NAME,
  p.COLUMN_NAME,
  p.COLUMN_TYPE,
  t.NUM_ROWS,
  p.QTD_NULL,
  p.NULL_PERCENTAGE,
  p.QTD_DISTINCT,
  j.BINARY_VALUE,
  j.BINARY_COUNT,
  ROUND(j.BINARY_COUNT / t.NUM_ROWS * 100, 6) AS BINARY_PERCENTAGE,
  j.LAST_ANALYZED,
  p.ID_DI_INGEST_RUN
FROM DQ_PROFILE_COLUMN p,
  DQ_PROFILE_TABLE t,
  JSON_TABLE(p.PROFILE_CONTENT FORMAT JSON, '$' COLUMNS (
    LAST_ANALYZED                      TIMESTAMP(6)        PATH '$.oracle.last_analyzed',
    NESTED PATH '$.oracle.frequencies[*]' COLUMNS (
      BINARY_VALUE                     VARCHAR2(4000 BYTE) PATH '$.value',
      BINARY_COUNT                     NUMBER(12)          PATH '$.count'
    )
  )) j
WHERE t.DATA_REFERENCIA = p.DATA_REFERENCIA
  AND t.TABLE_NAME = p.TABLE_NAME
  AND p.PROFILE_TYPE = 'BINARY';

-- ============================================================================
-- VW_DQ_PROFILE_COLUMN_DATE: estatisticas das colunas DATE
-- ============================================================================
CREATE OR REPLACE VIEW VW_DQ_PROFILE_COLUMN_DATE AS
SELECT
  p.DATA_REFERENCIA,
  p.TABLE_NAME,
  p.COLUMN_NAME,
  p.COLUMN_TYPE,
  t.NUM_ROWS,
  p.QTD_NULL,
  p.NULL_PERCENTAGE,
  p.QTD_DISTINCT,
  j.MIN_DATE,
  j.MAX_DATE,
  j.DAYS_SPAN,
  j.QTD_OUTSIDE_REFERENCE,
  j.QTD_WEEKDAY_1,
  j.QTD_WEEKDAY_2,
  j.QTD_WEEKDAY_3,
  j.QTD_WEEKDAY_4,
  j.QTD_WEEKDAY_5,
  j.QTD_WEEKDAY_6,
  j.QTD_WEEKDAY_7,
  j.LAST_ANALYZED,
  p.ID_DI_INGEST_RUN
FROM DQ_PROFILE_COLUMN p,
  DQ_PROFILE_TABLE t,
  JSON_TABLE(p.PROFILE_CONTENT FORMAT JSON, '$' COLUMNS (
    MIN_DATE                           TIMESTAMP(6)        PATH '$.oracle.low_value',
    MAX_DATE                           TIMESTAMP(6)        PATH '$.oracle.high_value',
    DAYS_SPAN                          NUMBER(12)          PATH '$.computed.date.days_span',
    QTD_OUTSIDE_REFERENCE              NUMBER(12)          PATH '$.computed.date.qtd_outside_reference',
    QTD_WEEKDAY_1                      NUMBER(12)          PATH '$.computed.date.count_by_weekday."1"',
    QTD_WEEKDAY_2                      NUMBER(12)          PATH '$.computed.date.count_by_weekday."2"',
    QTD_WEEKDAY_3                      NUMBER(12)          PATH '$.computed.date.count_by_weekday."3"',
    QTD_WEEKDAY_4                      NUMBER(12)          PATH '$.computed.date.count_by_weekday."4"',
    QTD_WEEKDAY_5                      NUMBER(12)          PATH '$.computed.date.count_by_weekday."5"',
    QTD_WEEKDAY_6                      NUMBER(12)          PATH '$.computed.date.count_by_weekday."6"',
    QTD_WEEKDAY_7                      NUMBER(12)          PATH '$.computed.date.count_by_weekday."7"',
    LAST_ANALYZED                      TIMESTAMP(6)        PATH '$.oracle.last_analyzed'
  )) j
WHERE t.DATA_REFERENCIA = p.DATA_REFERENCIA
  AND t.TABLE_NAME = p.TABLE_NAME
  AND p.PROFILE_TYPE = 'DATE';
