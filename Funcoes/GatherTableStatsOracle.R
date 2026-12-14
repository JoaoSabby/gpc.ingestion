#' @title Coletar as estatísticas da partição carregada
#'
#' @usage
#' GatherTableStatsOracle(sealedTable)
#'
#' @description
#' Coleta as estatísticas do otimizador do Oracle na partição carregada e selada.
#'
#' @details
#' Executa \code{oracle_gather_TABLE_STATS.sql}, com
#' \code{DBMS_STATS.GATHER_TABLE_STATS} restrito à partição de destino. É o último
#' passo da fase Integration, antes do manifesto \code{CONCLUDED}.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(GatherTableStatsOracle, code = FALSE), "GatherTableStatsOracle")`
#'
#' @param sealedTable \code{tibble} devolvido por \code{\link{SealTableOracle}}, com
#'   \code{TABLE_NAME} e \code{PARTITION_NAME}.
#'
#' @return O próprio \code{sealedTable}.
#'
#' @seealso \code{\link{SealTableOracle}}, \code{\link{PublishManifest}}
#'
#' @references
#' Oracle Database 19c PL/SQL Packages and Types Reference: DBMS_STATS.
#' \url{https://docs.oracle.com/en/database/oracle/oracle-database/19/arpls/DBMS_STATS.html}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' tableStats <- GatherTableStatsOracle(sealedTable = sealedTable)
#' }
#'
#' @export
GatherTableStatsOracle <- function(sealedTable){

  ## Coleta as estatisticas do otimizador da particao selada
  LoggerPipelineBlock("Coleta as estatisticas do otimizador da particao selada")
  DuckdbOracleExecuteTemplate(
    fileTemplate = "oracle_gather_TABLE_STATS.sql",
    tagsTemplate = list(
      tag_table_name = sealedTable$TABLE_NAME,
      tag_partition_name = sealedTable$PARTITION_NAME
    )
  )

  # Retorna a particao com estatisticas coletadas
  return(sealedTable)
}
####
## Fim
#
