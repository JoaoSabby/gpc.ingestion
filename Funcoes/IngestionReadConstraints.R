#' @title Ler as regras da tabela de destino no dicionário Oracle
#'
#' @usage
#' IngestionReadConstraints(tableInfo)
#'
#' @description
#' Passo `READ_CONSTRAINTS` (fase Transformation, etapa Cleansing). Lê do dicionário
#' Oracle as colunas, tipos, tamanhos, nulidade, CHECKs e a chave primária da tabela de
#' destino e define o tipo DuckDB de cada coluna.
#'
#' @param tableInfo Lista com `TABLE_CODE`, `TABLE_NAME`, `BATCH_NUM` e `LOAD_MODE`.
#'
#' @details
#' Cada tipo Oracle recebe um tipo DuckDB aceito pelo `COPY` do oraduck e uma família,
#' usada na conversão e na validação:
#'
#' | Oracle | DuckDB | Família |
#' | --- | --- | --- |
#' | `VARCHAR2`, `NVARCHAR2`, `CHAR`, `NCHAR` | `VARCHAR` | `TEXT` |
#' | `NUMBER(p,s)` | `DECIMAL(p,s)`, com p limitado a 38 | `NUMBER` |
#' | `NUMBER` sem precisão e escala 0 | `DECIMAL(38,0)` | `NUMBER` |
#' | `NUMBER` sem precisão e sem escala, `FLOAT` (= `FLOAT(126)`) | `DECIMAL(38,10)` | `NUMBER` |
#' | `BINARY_FLOAT`, `BINARY_DOUBLE` | `DOUBLE` (o `BINARY_FLOAT` é convertido antes em `FLOAT`) | `NUMBER` |
#' | `DATE`, `TIMESTAMP` (sem fuso) | `TIMESTAMP` | `DATETIME` |
#'
#' A coluna `MAX_SCALE` vale 10 no `NUMBER` sem precisão e sem escala e no `FLOAT` (subtipo
#' decimal de `NUMBER`, com até 38 dígitos): a validação rejeita
#' valor com mais casas decimais, em vez de arredondá-lo, e o `DECIMAL` evita a perda de
#' dígitos que o `DOUBLE` causaria acima de 15 algarismos.
#' A coluna `TIME_PRECISION` guarda as casas de fração de segundo do destino (0 em
#' `DATE`; `p` em `TIMESTAMP(p)`), usadas na validação das datas.
#'
#' Outros tipos (`CLOB`, `BLOB`, `RAW`, `TIMESTAMP` com fuso, `FLOAT(p)` com `p` < 126 e
#' afins) são erro, pois o `COPY` do oraduck não os aceita ou o Oracle arredondaria o
#' valor a uma precisão que a validação não reproduz. Também é erro o `NUMBER(p,s)` com
#' escala negativa ou maior que a precisão, que o DuckDB não representa. A tabela
#' precisa existir e ter chave primária: a PK valida duplicatas, guia a carga `PRIMARY_KEY` e a reconciliação
#' R4. Tabelas no modo `DATA_REFERENCIA` precisam da coluna `DATA_REFERENCIA`.
#'
#' @section Fluxo lógico:
#' 1. Lê colunas, CHECKs e PK do dicionário.
#' 1. Valida existência da tabela, PK e `DATA_REFERENCIA` nas tabelas no modo `DATA_REFERENCIA`.
#' 1. Define tipo DuckDB e família de cada coluna; tipo não suportado é erro.
#'
#' @section Estrutura da função:
#' `r flow_embed(
#'   flow_view(IngestionReadConstraints, prefix = "#", code = FALSE, narrow = TRUE),
#'   "IngestionReadConstraints_fluxo"
#' )`
#'
#' @section Funções chamadas:
#' `r flow_embed(
#'   flow_view_deps(
#'     IngestionReadConstraints, max_depth = 2, show_imports = "packages", lines = FALSE
#'   ),
#'   "IngestionReadConstraints_dependencias"
#' )`
#'
#' @returns Lista com `value` e `manifest` vazio. `value` é uma lista com `columns`
#'   (data frame com `COLUMN_NAME`, `DATA_TYPE`, `DATA_LENGTH`, `CHAR_LENGTH`, `CHAR_USED`,
#'   `NULLABLE`, `CHARACTER_SET`, `MAX_SCALE`, `TIME_PRECISION`,
#'   `DUCKDB_TYPE` e `TYPE_FAMILY`), `checks` (data frame com `CONSTRAINT_NAME` e
#'   `SEARCH_CONDITION`), `primary_key` (vetor de colunas) e `primary_key_name`.
#'
#' @examples
#' \dontrun{
#' IngestionReadConstraints(tableInfo)$value$primary_key
#' }
#'
#' @seealso \code{\link{IngestionValidateStage}}
#'
#' @references
#' Oracle Database Reference 19c: ALL_TAB_COLS, ALL_CONSTRAINTS e ALL_CONS_COLUMNS.
#' \url{https://docs.oracle.com/en/database/oracle/oracle-database/19/refrn/}
#'
#' OraDuck: tipos aceitos no COPY. \url{https://github.com/hugues31/oraduck}
#'
#' @importFrom cli cli_abort
#' @export
IngestionReadConstraints <- function(tableInfo) {

  # Tags comuns das consultas ao dicionario
  tableTags <- list(tag_table_name = tableInfo$TABLE_NAME)

  # Colunas, CHECKs e PK da tabela de destino
  oracleColumns <- DuckdbOracleQuery(TemplateRender(
    fileTemplate = "oracle_select_TABLE_COLUMNS.sql.template", tagsTemplate = tableTags
  ))
  oracleChecks <- DuckdbOracleQuery(TemplateRender(
    fileTemplate = "oracle_select_TABLE_CHECKS.sql.template", tagsTemplate = tableTags
  ))
  oraclePrimaryKey <- DuckdbOracleQuery(TemplateRender(
    fileTemplate = "oracle_select_TABLE_PRIMARY_KEY.sql.template", tagsTemplate = tableTags
  ))

  # A tabela precisa existir, ter PK e, no modo DATA_REFERENCIA, ter a coluna DATA_REFERENCIA
  if (nrow(oracleColumns) == 0L) {
    cli::cli_abort("Tabela {.val BDQ.{tableInfo$TABLE_NAME}} sem colunas no dicionário (inexistente?).")
  }
  if (nrow(oraclePrimaryKey) == 0L) {
    cli::cli_abort("Tabela {.val BDQ.{tableInfo$TABLE_NAME}} sem chave primária.")
  }
  if (identical(tableInfo$LOAD_MODE, "DATA_REFERENCIA") && !"DATA_REFERENCIA" %in% oracleColumns$COLUMN_NAME) {
    cli::cli_abort("Tabela no modo DATA_REFERENCIA {.val BDQ.{tableInfo$TABLE_NAME}} sem a coluna DATA_REFERENCIA.")
  }

  # Tipo DuckDB e familia de cada coluna Oracle
  isText <- oracleColumns$DATA_TYPE %in% c("VARCHAR2", "NVARCHAR2", "CHAR", "NCHAR")
  numberScale <- ifelse(is.na(oracleColumns$DATA_SCALE), 0, oracleColumns$DATA_SCALE)
  isDecimal <- oracleColumns$DATA_TYPE == "NUMBER" & !is.na(oracleColumns$DATA_PRECISION) &
    numberScale >= 0 & numberScale <= oracleColumns$DATA_PRECISION
  isInteger <- oracleColumns$DATA_TYPE == "NUMBER" & is.na(oracleColumns$DATA_PRECISION) &
    !is.na(oracleColumns$DATA_SCALE) & oracleColumns$DATA_SCALE == 0
  isUnbounded <- (oracleColumns$DATA_TYPE == "FLOAT" & oracleColumns$DATA_PRECISION %in% 126) |
    (oracleColumns$DATA_TYPE == "NUMBER" & is.na(oracleColumns$DATA_PRECISION) &
    is.na(oracleColumns$DATA_SCALE))
  isDouble <- oracleColumns$DATA_TYPE %in% c("BINARY_FLOAT", "BINARY_DOUBLE")
  isDatetime <- oracleColumns$DATA_TYPE == "DATE" |
    (startsWith(oracleColumns$DATA_TYPE, "TIMESTAMP") & !grepl("TIME ZONE", oracleColumns$DATA_TYPE, fixed = TRUE))

  # Tipos fora da tabela de conversao interrompem a tabela
  unsupportedColumns <- oracleColumns$COLUMN_NAME[!(isText | isDecimal | isInteger | isUnbounded | isDouble | isDatetime)]
  if (length(unsupportedColumns) > 0L) {
    cli::cli_abort("Colunas com tipo não suportado na carga: {.val {unsupportedColumns}}.")
  }

  # Monta tipo e familia de forma vetorizada
  oracleColumns$DUCKDB_TYPE <- ifelse(
    isText, "VARCHAR",
    ifelse(isDecimal,
      sprintf("DECIMAL(%d,%d)", pmin(as.integer(oracleColumns$DATA_PRECISION), 38L), as.integer(numberScale)),
      ifelse(isInteger, "DECIMAL(38,0)", ifelse(isUnbounded, "DECIMAL(38,10)", ifelse(isDouble, "DOUBLE", "TIMESTAMP")))
    )
  )
  oracleColumns$TYPE_FAMILY <- ifelse(isText, "TEXT", ifelse(isDatetime, "DATETIME", "NUMBER"))
  oracleColumns$MAX_SCALE <- ifelse(isUnbounded, 10L, NA_integer_)
  oracleColumns$TIME_PRECISION <- ifelse(
    oracleColumns$DATA_TYPE == "DATE", 0L,
    suppressWarnings(as.integer(sub("^TIMESTAMP\\(([0-9])\\)$", "\\1", oracleColumns$DATA_TYPE)))
  )

  list(
    value = list(
      columns = oracleColumns,
      checks = oracleChecks,
      primary_key = oraclePrimaryKey$COLUMN_NAME,
      primary_key_name = oraclePrimaryKey$CONSTRAINT_NAME[[1L]]
    ),
    manifest = list()
  )
}
####
## Fim
#
