#' @title Conferir a tabela de destino no Oracle
#'
#' @usage
#' CheckTableOracle(sourceZip)
#'
#' @description
#' Confere que a tabela de destino da carga existe no schema da conexão Oracle.
#'
#' @details
#' A consulta lê a visão `SYS.USER_TABLES` pela `Db()`: o schema da tabela é o do usuário
#' da conexão, o que serve ao banco de desenvolvimento e ao de produção. A função interrompe
#' com erro quando a tabela não existe; o nome conferido é gravado no log do pipeline.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(CheckTableOracle, code = FALSE), "CheckTableOracle")`
#'
#' @param sourceZip `tibble` devolvido por \code{\link{CheckSourceZip}}, com
#'   `TABLE_CODE`, `DATA_REFERENCIA`, `TABLE_NAME` e `LOAD_MODE`.
#'
#' @return `tibble` de uma linha com `TABLE_CODE`, `DATA_REFERENCIA`, `TABLE_NAME` e
#'   `LOAD_MODE`.
#'
#' @seealso \code{\link{CheckSourceZip}}, \code{\link{CheckLoadedPartitionOracle}},
#'   \code{\link{ReadTableStructureOracle}}
#'
#' @references
#' Oracle Database 19c Reference: ALL_TABLES (USER_TABLES).
#' \url{https://docs.oracle.com/en/database/oracle/oracle-database/19/refrn/ALL_TABLES.html}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' targetTable <- CheckTableOracle(sourceZip = sourceZip)
#' }
#'
#' @export
CheckTableOracle <- function(sourceZip){

  ## Confere a existencia da tabela de destino no schema da conexao
  LoggerPipelineBlock("Confere a existencia da tabela de destino no schema da conexao")

  # Nome da tabela de destino
  tableName <- sourceZip$TABLE_NAME

  # Tabelas do schema da conexao com o nome da tabela de destino
  tableCount <- Db(
    tableName = "USER_TABLES",
    schemaName = "SYS",
    driverOracle = "duckdb_oraduck",
    exibirTabela = FALSE
  ) |>
    filter(TABLE_NAME == !!tableName) |>
    summarise(N_TABLES = n()) |>
    DbPull(columnName = "N_TABLES")

  # Tabela presente no schema da conexao
  isTargetTable <- (tableCount == 1L)

  # Interrompe quando a tabela nao existe
  if(!isTargetTable){
    cli_abort("Tabela {.val {tableName}} inexistente no Oracle.")
  }

  ## Registra a tabela conferida no log do pipeline
  LoggerPipelineBlock(
    blockDescription = "Registra a tabela conferida no log do pipeline",
    TABLE_NAME = tableName
  )

  ## Monta a descricao da tabela de destino conferida
  LoggerPipelineBlock("Monta a descricao da tabela de destino conferida")
  targetTable <- tibble(
    TABLE_CODE = sourceZip$TABLE_CODE,
    DATA_REFERENCIA = sourceZip$DATA_REFERENCIA,
    TABLE_NAME = tableName,
    LOAD_MODE = sourceZip$LOAD_MODE
  )

  # Retorna a tabela de destino conferida
  return(targetTable)
}
####
## Fim
#
