#' @title Gerar o Painel Global da ingestão
#'
#' @usage
#' CreateGlobalPanel()
#'
#' @description
#' Gera o Painel Global em HTML autocontido: a Visão geral da ingestão ao longo dos
#' meses e a aba Ingestões, que leva ao Painel Ingestion de cada tabela no mês.
#'
#' @details
#' Renderiza \code{Sources/painel_global/painel_global.qmd} em
#' \code{path_report/painel_ingestao.html}, substituindo o anterior. A
#' \code{\link{IngestCurrent}} chama esta função quando \code{resultPanel = TRUE},
#' depois dos pipelines e antes da interrupção por falha.
#'
#' Uma falha na geração vira aviso e não interrompe a ingestão, pois o painel é só de
#' acompanhamento.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(CreateGlobalPanel, code = FALSE), "CreateGlobalPanel")`
#'
#' @return Texto com o caminho do Painel Global, ou \code{NA} quando não foi gerado.
#'
#' @seealso \code{\link{RenderQuartoPanel}}, \code{\link{CreateIngestionPanel}}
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
#' panelFile <- CreateGlobalPanel()
#' }
#'
#' @export
CreateGlobalPanel <- function(){

  ## Define o arquivo do Painel Global
  panelFile <- file.path(ConfigGet("path_report"), "painel_ingestao.html")

  ## Gera o painel; a falha dele vira aviso e nao interrompe a task, pois e de acompanhamento
  panelFile <- tryCatch(
    expr = {

      # Renderiza o documento do Painel Global
      RenderQuartoPanel(
        qmdFile = "/soft/bdq/link/ufrgs/gpc.ingestion/Sources/painel_global/painel_global.qmd",
        panelFile = panelFile
      )

      # Informa o arquivo gerado
      cli_inform("Painel Global: {.file {panelFile}}.")

      # Caminho do painel gerado
      panelFile
    },
    error = function(panelError){

      # Mensagem do erro
      errorMessage <- conditionMessage(panelError)

      # Avisa sem interromper a task
      cli_warn("O Painel Global não foi gerado: {errorMessage}")

      # Retorna ausente
      return(NA_character_)
    }
  )

  # Retorna o caminho do Painel Global; ausente quando nao foi gerado
  return(panelFile)
}
####
## Fim
#
