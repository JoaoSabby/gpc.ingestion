#' @title Selar a partição carregada no Oracle
#'
#' @usage
#' SealTableOracle(reconciledTable)
#'
#' @description
#' Dá à partição carregada o nome final e a coloca em modo somente leitura, protegendo
#' a carga conferida contra escrita.
#'
#' @details
#' A operação usa o template \code{oracle_alter_PARTITION_READ_ONLY.sql}, com a
#' partição identificada por \code{PARTITION_ALTER} e renomeada para
#' \code{PARTITION_NAME}. Partições somente leitura são recurso do Oracle a partir da
#' versão 12.2.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(SealTableOracle, code = FALSE), "SealTableOracle")`
#'
#' @param reconciledTable \code{tibble} devolvido por
#'   \code{\link{ReconcileTableOracle}}.
#'
#' @return \code{tibble} de uma linha com \code{TABLE_CODE}, \code{DATA_REFERENCIA},
#'   \code{TABLE_NAME} e \code{PARTITION_NAME}.
#'
#' @seealso \code{\link{ReconcileTableOracle}}, \code{\link{GatherTableStatsOracle}}
#'
#' @references
#' Oracle (2024). VLDB and Partitioning Guide 19c: Read-Only Partitions.
#' \url{https://docs.oracle.com/en/database/oracle/oracle-database/19/vldbg/}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' sealedTable <- SealTableOracle(reconciledTable = reconciledTable)
#' }
#'
#' @export
SealTableOracle <- function(reconciledTable){

  ## Nomeia a particao e a fecha para escrita
  LoggerPipelineBlock("Nomeia a particao e a fecha para escrita")
  DuckdbOracleExecuteTemplate(
    fileTemplate = "oracle_alter_PARTITION_READ_ONLY.sql",
    tagsTemplate = list(
      tag_table_name = reconciledTable$TABLE_NAME,
      tag_partition_name = reconciledTable$PARTITION_NAME,
      tag_partition_alter = reconciledTable$PARTITION_ALTER
    )
  )

  ## Monta a particao selada: chave da carga, tabela e nome final da particao
  LoggerPipelineBlock("Monta a particao selada: chave da carga, tabela e nome final da particao")
  sealedTable <- select(reconciledTable, TABLE_CODE, DATA_REFERENCIA, TABLE_NAME, PARTITION_NAME)

  # Retorna a particao selada
  return(sealedTable)
}
####
## Fim
#
