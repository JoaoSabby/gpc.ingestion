#' @title Compor a chave única da carga
#'
#' @usage
#' ComposeUniqueKey(tableStructure)
#'
#' @description
#' Nó da fase Contract. Lê os índices `UNIQUE` da tabela de destino e devolve as colunas
#' da chave usada na carga: na detecção de chave repetida e no `MERGE`.
#'
#' @details
#' A consulta vai inteira ao Oracle pelo template `oracle_select_TABLE_UNIQUE_KEYS.sql`,
#' sobre `USER_INDEXES` e `USER_IND_COLUMNS`. A chave escolhida é o índice `UNIQUE` que não
#' é só a coluna surrogate `ID_`; sem ele, o primeiro. A função interrompe quando a tabela
#' não tem índice `UNIQUE`, porque sem chave não há como apontar repetição nem fazer o
#' `MERGE`.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(ComposeUniqueKey, code = FALSE), "ComposeUniqueKey")`
#'
#' @param tableStructure `tibble` devolvido por \code{\link{ReadTableStructureOracle}}.
#'
#' @return `tibble` com uma linha por coluna da chave, na ordem do índice:
#'   `DATA_REFERENCIA`, `TABLE_CODE`, `UNIQUE_KEY_NAME` e `COLUMN_TABLE`.
#'
#' @seealso \code{\link{ValidateTableBatch}}, \code{\link{InsertTableOracle}}
#'
#' @references
#' Oracle Database 19c Reference: ALL_INDEXES e ALL_IND_COLUMNS (visões USER_*).
#' \url{https://docs.oracle.com/en/database/oracle/oracle-database/19/refrn/}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' uniqueKey <- ComposeUniqueKey(tableStructure = tableStructure)
#' }
#'
#' @export
ComposeUniqueKey <- function(tableStructure){

  ## Le as colunas dos indices UNIQUE, com a marca da chave escolhida para a carga
  LoggerPipelineBlock("Le as colunas dos indices UNIQUE, com a marca da chave escolhida para a carga")
  oracleKeys <- DuckdbOracleQueryTemplate(
    fileTemplate = "oracle_select_TABLE_UNIQUE_KEYS.sql",
    tagsTemplate = list(tag_table_name = tableStructure$TABLE_NAME)
  )

  ## Separa as colunas da chave escolhida, na ordem do indice
  LoggerPipelineBlock("Separa as colunas da chave escolhida, na ordem do indice")
  uniqueKey <- oracleKeys |>
    filter(IS_UNIQUE_KEY == 1L) |>
    arrange(POSITION) |>
    transmute(
      DATA_REFERENCIA = tableStructure$DATA_REFERENCIA,
      TABLE_CODE = tableStructure$TABLE_CODE,
      UNIQUE_KEY_NAME = INDEX_NAME,
      COLUMN_TABLE = COLUMN_NAME
    )

  # Tabela sem indice UNIQUE
  isMissingKey <- (nrow(uniqueKey) == 0L)

  # Interrompe quando a tabela nao tem chave unica
  if(isMissingKey){
    cli_abort("Tabela {.val {tableStructure$TABLE_NAME}} sem índice UNIQUE para a chave da carga.")
  }

  ## Registra a chave no log do pipeline
  LoggerPipelineBlock(
    blockDescription = "Registra a chave no log do pipeline",
    UNIQUE_KEY_NAME = uniqueKey$UNIQUE_KEY_NAME[1L],
    UNIQUE_KEY = str_flatten(
      string = uniqueKey$COLUMN_TABLE,
      collapse = ", "
    )
  )

  # Retorna as colunas da chave unica da carga
  return(uniqueKey)
}
####
## Fim
#
