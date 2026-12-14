#' @title Copiar as linhas válidas para a _STAGE do Oracle
#'
#' @usage
#' CopyTableStageOracle(enrichedTable, tableStructure)
#'
#' @description
#' Recria a `BDQ.<TABELA>_STAGE` vazia, cria nela as regras da tabela oficial como
#' constraints desabilitadas e copia em massa as linhas sem apontamento da tabela de
#' trabalho.
#'
#' @details
#' Etapas:
#'
#' 1. Confere que a tabela de trabalho tem todas as colunas da tabela oficial; a falta
#'    de coluna (sem origem no TXT nem no enriquecimento) interrompe com erro.
#' 1. Recria a `_STAGE` por CTAS (`oracle_create_TABLE_STAGE.sql`), sem índices, em
#'    `NOLOGGING`, com `LINE_NUMBER` e tipos largos que aceitam nulo
#'    (`VARCHAR2(4000 BYTE)`, `NUMBER(38,s)`, `DATE`, `TIMESTAMP(6)`), para que todo
#'    valor chegue ao Oracle e seja reprovado pelas constraints, e não pela cópia.
#' 1. Monta as constraints `CHECK` desabilitadas: nulidade (`NOT_NULL`), tamanho em
#'    caracteres ou bytes (`LENGTH`), dígitos inteiros
#'    (`PRECISION`: \eqn{|x| < 10^{p-s}}) e os `CHECK` da oficial, com nomes
#'    `ST_<TABLE_CODE>_<n>`.
#' 1. Copia as linhas com `len(FINDINGS) = 0` por `COPY ... (FORMAT ORADUCK)` em
#'    caminho direto (`duckdb_copy_TABLE_STAGE.sql`).
#' 1. Confere a contagem da `_STAGE` contra as linhas sem apontamento.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(CopyTableStageOracle, code = FALSE), "CopyTableStageOracle")`
#'
#' @param enrichedTable `tibble` devolvido por \code{\link{EnrichTable}}, com
#'   `TABLE_CODE`, `TABLE_NAME` e `SOURCE_TABLE` (tabela de trabalho).
#' @param tableStructure `tibble` devolvido por \code{\link{ReadTableStructureOracle}},
#'   com as listas `COLUMNS` (colunas e tipos da oficial) e `CHECKS`.
#'
#' @return `enrichedTable` acrescido de `STAGE_ROW_COUNT` (`integer64`) e
#'   `STAGE_CONSTRAINTS` (lista com `CONSTRAINT_NAME`, `RULE`, `COLUMN_NAME` e
#'   `ORIGINAL_NAME` de cada constraint).
#'
#' @seealso \code{\link{ValidateTableStageOracle}}, \code{\link{InsertTableOracle}}
#'
#' @references
#' Oracle Database 19c SQL Language Reference: CREATE TABLE (constraint states).
#' \url{https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/constraint.html}
#'
#' oraduck: DuckDB extension for Oracle direct path load.
#' \url{https://github.com/cofin/duckdb-oracle}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' stageTable <- CopyTableStageOracle(
#'   enrichedTable = enrichedTable,
#'   tableStructure = tableStructure
#' )
#' }
#'
#' @export
CopyTableStageOracle <- function(enrichedTable, tableStructure){

  ## Confere que a tabela de trabalho tem todas as colunas da tabela oficial
  LoggerPipelineBlock("Confere que a tabela de trabalho tem todas as colunas da tabela oficial")

  # Colunas da tabela oficial, na ordem do Oracle
  oracleColumns <- tableStructure$COLUMNS[[1L]]

  # Colunas do Oracle sem origem no TXT e sem enriquecimento
  missingColumns <- setdiff(
    oracleColumns$COLUMN_NAME,
    tbl(DuckdbConnection(), I(enrichedTable$SOURCE_TABLE)) |>
      colnames()
  )

  # Interrompe quando falta coluna, que deve vir do TXT ou de EnrichTable_<TABLE_NAME>
  if(length(missingColumns) > 0L){
    cli_abort("Colunas sem origem no TXT nem no enriquecimento: {.val {missingColumns}}.")
  }

  ## Recria a _STAGE vazia por CTAS, sem indices, em NOLOGGING e aceitando nulo
  LoggerPipelineBlock("Recria a _STAGE vazia por CTAS, sem indices, em NOLOGGING e aceitando nulo")

  # Colunas da oficial entre aspas
  columnQuoted <- paste0('"', oracleColumns$COLUMN_NAME, '"')

  # Tipo largo de cada coluna na _STAGE, para que todo valor chegue ao Oracle e seja
  # reprovado pelas constraints, e nao pelo COPY
  stageTypes <- fcase(
    oracleColumns$DATA_TYPE %in% c("VARCHAR2", "CHAR"), "VARCHAR2(4000 BYTE)",
    oracleColumns$DATA_TYPE == "NUMBER", paste0("NUMBER(38,", oracleColumns$DATA_SCALE, ")"),
    oracleColumns$DATA_TYPE == "DATE", "DATE",
    default = "TIMESTAMP(6)"
  )

  # Recria a _STAGE com LINE_NUMBER e as colunas da oficial
  DuckdbOracleExecuteTemplate(
    fileTemplate = "oracle_create_TABLE_STAGE.sql",
    tagsTemplate = list(
      tag_table_name = enrichedTable$TABLE_NAME,
      tag_column_definitions = stri_flatten(
        c(
          "CAST(NULL AS NUMBER(10,0)) AS LINE_NUMBER",
          paste0("CAST(NULL AS ", stageTypes, ") AS ", columnQuoted)
        ),
        collapse = ", "
      )
    )
  )

  ## Monta as constraints da _STAGE: nulidade, tamanho, precisao e CHECKs da oficial
  LoggerPipelineBlock(
    "Monta as constraints da _STAGE: nulidade, tamanho, precisao e CHECKs da oficial"
  )

  # Coluna obrigatoria na oficial
  notNullRules <- oracleColumns |>
    filter(NULLABLE == "N") |>
    transmute(
      RULE = "NOT_NULL",
      COLUMN_NAME,
      ORIGINAL_NAME = NA_character_,
      CONDITION = paste0('"', COLUMN_NAME, '" IS NOT NULL')
    )

  # Texto acima do tamanho da oficial, em caracteres ou em bytes
  lengthRules <- oracleColumns |>
    filter(DATA_TYPE %in% c("VARCHAR2", "CHAR")) |>
    transmute(
      RULE = "LENGTH",
      COLUMN_NAME,
      ORIGINAL_NAME = NA_character_,
      CONDITION = fifelse(
        CHAR_USED == "C",
        paste0('LENGTH("', COLUMN_NAME, '") <= ', CHAR_LENGTH),
        paste0('LENGTHB("', COLUMN_NAME, '") <= ', DATA_LENGTH)
      )
    )

  # Numero com mais digitos inteiros que a precisao da oficial
  precisionRules <- oracleColumns |>
    filter(DATA_TYPE == "NUMBER") |>
    transmute(
      RULE = "PRECISION",
      COLUMN_NAME,
      ORIGINAL_NAME = NA_character_,
      CONDITION = paste0(
        'ABS("', COLUMN_NAME, '") < POWER(10, ', DATA_PRECISION - DATA_SCALE, ")"
      )
    )

  # CHECKs da oficial, com o nome original
  checkRules <- tableStructure$CHECKS[[1L]] |>
    transmute(
      RULE = "CHECK",
      COLUMN_NAME = NA_character_,
      ORIGINAL_NAME = CONSTRAINT_NAME,
      CONDITION = SEARCH_CONDITION
    )

  # Constraints da _STAGE, com nome proprio pelo codigo da tabela e pela ordem
  stageConstraints <- bind_rows(notNullRules, lengthRules, precisionRules, checkRules) |>
    mutate(
      CONSTRAINT_NAME = paste0("ST_", str_to_upper(enrichedTable$TABLE_CODE), "_", row_number())
    )

  # Cria as constraints desabilitadas, validadas depois pela ValidateTableStageOracle
  if(nrow(stageConstraints) > 0L){
    DuckdbOracleExecuteTemplate(
      fileTemplate = "oracle_alter_TABLE_STAGE_CONSTRAINT.sql",
      tagsTemplate = list(
        tag_table_name = enrichedTable$TABLE_NAME,
        tag_constraint_definitions = stri_flatten(
          paste0(
            "CONSTRAINT ", stageConstraints$CONSTRAINT_NAME, " CHECK (",
            stageConstraints$CONDITION, ") DISABLE"
          ),
          collapse = ",\n  "
        )
      )
    )
  }

  ## Copia para a _STAGE as linhas sem apontamento, em direct path
  LoggerPipelineBlock("Copia para a _STAGE as linhas sem apontamento, em direct path")
  DuckdbExecuteTemplate(
    fileTemplate = "duckdb_copy_TABLE_STAGE.sql",
    tagsTemplate = list(
      tag_table_name = enrichedTable$TABLE_NAME,
      tag_column_names = stri_flatten(c("LINE_NUMBER", columnQuoted), collapse = ", ")
    )
  )

  ## Confere as linhas copiadas com as linhas sem apontamento
  LoggerPipelineBlock("Confere as linhas copiadas com as linhas sem apontamento")

  # Linhas sem apontamento na tabela de trabalho
  validRowCount <- tbl(DuckdbConnection(), I(enrichedTable$SOURCE_TABLE)) |>
    filter(sql("len(FINDINGS) = 0")) |>
    count() |>
    DbPull("n") |>
    as.integer64()

  # Linhas na _STAGE, contadas no Oracle
  stageRowCount <- DuckdbOracleQueryTemplate(
    fileTemplate = "oracle_select_TABLE_STAGE_COUNT.sql",
    tagsTemplate = list(
      tag_table_name = enrichedTable$TABLE_NAME
    )
  )$N_STAGE |>
    as.integer64()

  # Interrompe quando a copia diverge das linhas sem apontamento
  if(stageRowCount != validRowCount){
    cli_abort("A _STAGE tem {stageRowCount} linhas; esperado {validRowCount}.")
  }

  ## Monta a _STAGE carregada: tabela enriquecida, linhas copiadas e constraints
  LoggerPipelineBlock("Monta a _STAGE carregada: tabela enriquecida, linhas copiadas e constraints")

  # Nome, regra, coluna e nome original de cada constraint, para o rastreio das excecoes
  constraintRules <- select(stageConstraints, CONSTRAINT_NAME, RULE, COLUMN_NAME, ORIGINAL_NAME)

  # Tabela enriquecida com as linhas copiadas e as constraints da _STAGE
  stageTable <- enrichedTable |>
    mutate(
      STAGE_ROW_COUNT = stageRowCount,
      STAGE_CONSTRAINTS = list(constraintRules)
    )

  # Retorna a _STAGE carregada
  return(stageTable)
}
####
## Fim
#
