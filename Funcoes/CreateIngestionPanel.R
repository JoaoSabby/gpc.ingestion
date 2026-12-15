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
#' painel. A falha da renderização vira aviso e não reprova a entrega, já \code{CONCLUDED}.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(CreateIngestionPanel, code = FALSE), "CreateIngestionPanel")`
#'
#' @param workTables \code{tibble} do nó \code{workTables}, com \code{TABLE_CODE},
#'   \code{DATA_REFERENCIA}, \code{TABLE_NAME}, \code{ID_DI_INGEST_RUN} e
#'   \code{ID_DI_INGEST_MANIFEST}.
#'
#' @return \code{tibble} de \code{workTables} com a coluna \code{PANEL_FILE}, o caminho
#'   do Painel Ingestion, ou \code{NA} quando o painel não foi gerado.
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

  ## Gera o Painel Ingestion com o manifesto da entrega e o store da unidade; a falha do
  ## painel vira aviso e nao reprova a entrega, ja concluida
  LoggerPipelineBlock(paste(
    "Gera o Painel Ingestion com o manifesto da entrega e o store da unidade; a falha do",
    "painel vira aviso e nao reprova a entrega, ja concluida"
  ))
  panelFile <- tryCatch(
    expr = {
      # Renderiza o documento do Painel Ingestion
      RenderQuartoPanel(
        qmdFile = "/soft/bdq/link/ufrgs/gpc.ingestion/Sources/painel_results/painel_results.qmd",
        panelFile = panelFile,
        panelParams = list(
          manifest_id = workTables$ID_DI_INGEST_MANIFEST,
          store_path = tar_path_store()
        ),
        panelTitle = paste0(workTables$TABLE_NAME, " · ", str_sub(monthText, 1L, 7L))
      )

      # Caminho do painel gerado
      panelFile
    },
    error = function(panelError){

      # Mensagem do erro
      errorMessage <- conditionMessage(panelError)

      # Avisa sem reprovar a entrega
      cli_warn("O Painel Ingestion não foi gerado: {errorMessage}")

      # Retorna ausente
      return(NA_character_)
    }
  )

  ## Acrescenta o caminho do painel a entrega, ausente sem painel
  LoggerPipelineBlock("Acrescenta o caminho do painel a entrega, ausente sem painel")
  ingestionPanel <- workTables |>
    mutate(PANEL_FILE = panelFile)

  # Retorna a entrega com o caminho do Painel Ingestion
  return(ingestionPanel)
}
####
## Fim
#
