#' @title Ler a estrutura da tabela de destino no dicionário do Oracle
#'
#' @usage
#' ReadTableStructureOracle(targetTable)
#'
#' @description
#' Lê do dicionário do Oracle as colunas com os tipos, as constraints CHECK e as chaves
#' da tabela de destino, reunidas em uma linha com colunas de lista.
#'
#' @details
#' As leituras usam os templates \code{oracle_select_TABLE_COLUMNS.sql},
#' \code{oracle_select_TABLE_CHECKS.sql} e \code{oracle_select_TABLE_KEYS.sql}. A chave
#' única é formada pelas colunas marcadas com \code{IS_UNIQUE_KEY = 1}. Os tipos lidos
#' aqui definem o tratamento de texto da \code{\link{LoadSourceData}} (só
#' \code{VARCHAR2} e \code{CHAR}), as constraints da \code{_STAGE} e a chave do
#' \code{MERGE}.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(ReadTableStructureOracle, code = FALSE), "ReadTableStructureOracle")`
#'
#' @param targetTable \code{tibble} devolvido por \code{\link{CheckTableOracle}}, com a
#'   chave da carga e \code{TABLE_NAME}.
#'
#' @return \code{tibble} de uma linha com \code{TABLE_CODE}, \code{DATA_REFERENCIA},
#'   \code{TABLE_NAME} e as listas \code{COLUMNS}, \code{CHECKS}, \code{KEYS} e
#'   \code{UNIQUE_KEY}.
#'
#' @seealso \code{\link{CheckTableOracle}}, \code{\link{LoadSourceData}},
#'   \code{\link{CopyTableStageOracle}}, \code{\link{InsertTableOracle}}
#'
#' @references
#' Oracle (2024). Database Reference 19c: ALL_TAB_COLUMNS, ALL_CONSTRAINTS e
#' ALL_INDEXES.
#' \url{https://docs.oracle.com/en/database/oracle/oracle-database/19/refrn/}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' tableStructure <- ReadTableStructureOracle(targetTable = targetTable)
#' }
#'
#' @export
ReadTableStructureOracle <- function(targetTable){

  ## Le do dicionario do Oracle a estrutura da tabela de destino
  LoggerPipelineBlock("Le do dicionario do Oracle a estrutura da tabela de destino")

  # Colunas com tipo do motor de processamento, familia, escala e precisao de tempo
  oracleColumns <- DuckdbOracleQueryTemplate(
    fileTemplate = "oracle_select_TABLE_COLUMNS.sql",
    tagsTemplate = list(
      tag_table_name = targetTable$TABLE_NAME
    )
  )

  # CHECKs habilitados, sem os de nulidade simples
  oracleChecks <- DuckdbOracleQueryTemplate(
    fileTemplate = "oracle_select_TABLE_CHECKS.sql",
    tagsTemplate = list(
      tag_table_name = targetTable$TABLE_NAME
    )
  )

  # Colunas dos indices UNIQUE, com a marca da chave escolhida para a carga
  oracleKeys <- DuckdbOracleQueryTemplate(
    fileTemplate = "oracle_select_TABLE_KEYS.sql",
    tagsTemplate = list(
      tag_table_name = targetTable$TABLE_NAME
    )
  )

  ## Reune a estrutura da tabela de destino
  LoggerPipelineBlock("Reune a estrutura da tabela de destino")
  tableStructure <- tibble(
    TABLE_CODE = targetTable$TABLE_CODE,
    DATA_REFERENCIA = targetTable$DATA_REFERENCIA,
    TABLE_NAME = targetTable$TABLE_NAME,
    COLUMNS = list(oracleColumns),
    CHECKS = list(oracleChecks),
    KEYS = list(oracleKeys),
    UNIQUE_KEY = list(oracleKeys$COLUMN_NAME[oracleKeys$IS_UNIQUE_KEY == 1L])
  )

  # Retorna a chave da carga, a tabela, colunas, CHECKs, chaves e chave unica
  return(tableStructure)
}
####
## Fim
#
