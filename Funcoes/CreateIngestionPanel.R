#' @title Gerar o Painel Ingestion da entrega
#'
#' @usage
#' CreateIngestionPanel(workTables)
#'
#' @description
#' Nó da fase Conclusion: gera o Painel Ingestion da tabela no mês, em HTML autocontido,
#' com as abas Manifesto e Audit da entrega.
#'
#' @details
#' Roda depois de \code{\link{DropWorkTables}}, quando a entrega já está
#' \code{CONCLUDED}. O documento \code{Sources/painel_results/painel_results.qmd} recebe o
#' manifesto da entrega e a pasta do store da unidade, de onde lê o layout
#' (\code{sourceDataLayout}) e a estrutura da tabela de destino
#' (\code{tableStructure}).
#'
#' O painel vai para \code{path_report/<TABLE_NAME>/<AAAAMMDD>/index.html}, fora do
#' store, porque o \code{tar_destroy()} da próxima execução da unidade apaga o store. O
#' Painel Global liga cada mês a esse arquivo. Uma nova entrega do mês substitui o
#' painel.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(CreateIngestionPanel, code = FALSE), "CreateIngestionPanel")`
#'
#' @param workTables \code{tibble} do nó \code{workTables}, com \code{TABLE_CODE},
#'   \code{DATA_REFERENCIA}, \code{TABLE_NAME}, \code{ID_DI_INGEST_RUN} e
#'   \code{ID_DI_INGEST_MANIFEST}.
#'
#' @return \code{tibble} de \code{workTables} com a coluna \code{PANEL_FILE}, o caminho
#'   do Painel Ingestion.
#'
#' @seealso \code{\link{RenderQuartoPanel}}, \code{\link{CreateGlobalPanel}}
#'
#' @references
#' Quarto: Dashboards.
#' \url{https://quarto.org/docs/dashboards/}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' ingestionPanel <- CreateIngestionPanel(workTables)
#' }
#'
#' @export
CreateIngestionPanel <- function(workTables){

  ## Define o arquivo do Painel Ingestion da entrega
  LoggerPipelineBlock("Define o arquivo do Painel Ingestion da entrega")

  # Mes de referencia em texto (AAAA-MM-DD)
  monthText <- as.character(workTables$DATA_REFERENCIA)

  # Painel em path_report/<TABLE_NAME>/<AAAAMMDD>/index.html
  panelFile <- file.path(
    ConfigGet("path_report"),
    workTables$TABLE_NAME,
    str_remove_all(monthText, "-"),
    "index.html"
  )

  ## Gera o Painel Ingestion com o manifesto da entrega e o store da unidade
  LoggerPipelineBlock("Gera o Painel Ingestion com o manifesto da entrega e o store da unidade")
  RenderQuartoPanel(
    qmdFile = "/soft/bdq/link/ufrgs/gpc.ingestion/Sources/painel_results/painel_results.qmd",
    panelFile = panelFile,
    panelParams = list(
      manifest_id = workTables$ID_DI_INGEST_MANIFEST,
      store_path = tar_path_store()
    ),
    panelTitle = paste0(workTables$TABLE_NAME, " · ", str_sub(monthText, 1L, 7L))
  )

  ## Acrescenta o caminho do painel a entrega
  LoggerPipelineBlock("Acrescenta o caminho do painel a entrega")
  ingestionPanel <- workTables |>
    mutate(PANEL_FILE = panelFile)

  # Retorna a entrega com o caminho do Painel Ingestion
  return(ingestionPanel)
}
####
## Fim
#
