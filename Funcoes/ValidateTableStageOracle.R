#' @title Validar as constraints da _STAGE no Oracle
#'
#' @usage
#' ValidateTableStageOracle(stageTable)
#'
#' @description
#' Habilita as constraints da tabela \code{_STAGE} com \code{EXCEPTIONS INTO}, leva as
#' violações como apontamentos às linhas da tabela de trabalho no DuckDB e conta as
#' linhas reprovadas.
#'
#' @details
#' A tabela de exceções é esvaziada mesmo sem constraints, para que exceção de outra
#' carga não exclua linha desta; cada constraint é habilitada pelo template
#' \code{oracle_enable_TABLE_STAGE_CONSTRAINT.sql}, seguindo depois de cada violação.
#' As exceções, ligadas pelo \code{ROWID} ao \code{LINE_NUMBER}, entram na tabela de
#' trabalho pelo template \code{duckdb_update_TABLE_EXCEPTION.sql}. As linhas
#' reprovadas são as copiadas para a \code{_STAGE} que passaram a ter apontamento.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(ValidateTableStageOracle, code = FALSE), "ValidateTableStageOracle")`
#'
#' @param stageTable \code{tibble} devolvido por \code{\link{CopyTableStageOracle}},
#'   com \code{STAGE_CONSTRAINTS} (lista).
#'
#' @return O \code{stageTable} sem \code{STAGE_CONSTRAINTS} e acrescido de
#'   \code{EXCEPTION_ROW_COUNT}.
#'
#' @seealso \code{\link{CopyTableStageOracle}}, \code{\link{PublishAudit}},
#'   \code{\link{PublishProfile}}
#'
#' @references
#' Oracle (2024). Database SQL Language Reference 19c: constraint (exceptions_clause).
#' \url{https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/constraint.html}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' stageExceptions <- ValidateTableStageOracle(stageTable = stageTable)
#' }
#'
#' @export
ValidateTableStageOracle <- function(stageTable){

  ## Valida as constraints da _STAGE e registra as linhas que as violam
  LoggerPipelineBlock("Valida as constraints da _STAGE e registra as linhas que as violam")

  # Constraints criadas desabilitadas na _STAGE
  stageConstraints <- stageTable$STAGE_CONSTRAINTS[[1L]]

  # Tabela sem constraints a validar
  hasConstraints <- (nrow(stageConstraints) > 0L)

  # Esvazia a tabela de excecoes, mesmo sem constraints, para que excecao de outra carga
  # nao exclua linha desta, e habilita cada constraint com EXCEPTIONS INTO, seguindo depois
  # de cada violacao
  DuckdbOracleExecuteTemplate(
    fileTemplate = "oracle_enable_TABLE_STAGE_CONSTRAINT.sql",
    tagsTemplate = list(
      tag_table_name = stageTable$TABLE_NAME
    )
  )

  ## Acrescenta, nas linhas da tabela de trabalho, os apontamentos das excecoes da _STAGE,
  ## ligadas pelo ROWID ao LINE_NUMBER
  LoggerPipelineBlock(paste(
    "Acrescenta, nas linhas da tabela de trabalho, os apontamentos das excecoes da _STAGE,",
    "ligadas pelo ROWID ao LINE_NUMBER"
  ))
  if(hasConstraints){
    DuckdbExecuteTemplate(
      fileTemplate = "duckdb_update_TABLE_EXCEPTION.sql",
      tagsTemplate = list(
        tag_table_name = stageTable$TABLE_NAME,
        tag_constraint_rules = stri_flatten(
          paste0(
            "('", stageConstraints$CONSTRAINT_NAME, "', '", stageConstraints$RULE, "', ",
            fifelse(
              is.na(stageConstraints$COLUMN_NAME),
              "NULL::VARCHAR",
              paste0("'", stageConstraints$COLUMN_NAME, "'")
            ),
            ", ",
            fifelse(
              is.na(stageConstraints$ORIGINAL_NAME),
              "NULL::VARCHAR",
              paste0("'", stageConstraints$ORIGINAL_NAME, "'")
            ),
            ")"
          ),
          collapse = ",\n    "
        )
      )
    )
  }

  ## Conta as linhas da _STAGE reprovadas pelas constraints
  LoggerPipelineBlock("Conta as linhas da _STAGE reprovadas pelas constraints")

  # Linhas sem apontamento depois das excecoes
  validRowCount <- tbl(DuckdbConnection(), I(stageTable$SOURCE_TABLE)) |>
    filter(sql("len(FINDINGS) = 0")) |>
    count() |>
    DbPull("n") |>
    as.integer64()

  # Linhas copiadas para a _STAGE e reprovadas pelas constraints
  exceptionRowCount <- stageTable$STAGE_ROW_COUNT - validRowCount

  ## Registra as excecoes no log do pipeline
  LoggerPipelineBlock(
    blockDescription = "Registra as excecoes no log do pipeline",
    TABLE_NAME = stageTable$TABLE_NAME,
    EXCEPTION_ROW_COUNT = exceptionRowCount
  )

  ## Monta a _STAGE validada: _STAGE carregada e linhas reprovadas pelas constraints
  LoggerPipelineBlock(
    "Monta a _STAGE validada: _STAGE carregada e linhas reprovadas pelas constraints"
  )
  stageExceptions <- stageTable |>
    select(-STAGE_CONSTRAINTS) |>
    mutate(EXCEPTION_ROW_COUNT = exceptionRowCount)

  # Retorna a _STAGE validada
  return(stageExceptions)
}
####
## Fim
#
