#' @title Servir a página do painel de monitoramento do pipeline
#'
#' @usage
#' ServePipelineMonitor(monitorPlan, visualHost, visualPort)
#'
#' @description
#' Atende por HTTP a página do painel na raiz e a situação atual das unidades em
#' \code{/status}, em JSON e sem cache, até o servidor ser encerrado.
#'
#' @details
#' O servidor usa \code{runServer()} do \code{httpuv} e bloqueia o processo; por isso
#' roda em processo próprio, iniciado por \code{\link{StartPipelineMonitor}}. A
#' situação de cada requisição vem de \code{\link{ReadPipelineProgress}}.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(ServePipelineMonitor, code = FALSE), "ServePipelineMonitor")`
#'
#' @param monitorPlan Lista do plano do painel, com a página, as unidades e os passos.
#' @param visualHost Texto com o endereço de escuta.
#' @param visualPort Inteiro com a porta de escuta.
#'
#' @return \code{invisible(NULL)} quando o servidor é encerrado.
#'
#' @seealso \code{\link{StartPipelineMonitor}}, \code{\link{StopPipelineMonitor}}
#'
#' @references
#' httpuv: HTTP and WebSocket Server Library.
#' \url{https://cran.r-project.org/package=httpuv}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' ServePipelineMonitor(
#'   monitorPlan = monitorPlan,
#'   visualHost = "127.0.0.1",
#'   visualPort = 8765L
#' )
#' }
#'
#' @export
ServePipelineMonitor <- function(monitorPlan, visualHost, visualPort){

  ## Atende a pagina na raiz e a situacao atual em /status
  runServer(
    host = visualHost,
    port = visualPort,
    app  = list(
      call = function(httpRequest){

        # Requisicao da situacao atual
        isStatusRequest <- identical(httpRequest$PATH_INFO, "/status")

        # Qualquer outro caminho recebe a pagina
        if(!isStatusRequest){
          pageResponse <- list(
            status  = 200L,
            headers = list("Content-Type" = "text/html; charset=utf-8"),
            body    = monitorPlan$monitorPage
          )
          return(pageResponse)
        }

        # Situacao atual em JSON, sem cache
        statusResponse <- list(
          status  = 200L,
          headers = list("Content-Type" = "application/json", "Cache-Control" = "no-store"),
          body    = toJSON(
            x          = c(monitorPlan$monitorHeader, ReadPipelineProgress(monitorPlan)),
            auto_unbox = TRUE,
            dataframe  = "rows",
            digits     = NA
          )
        )

        # Retorna a resposta da situacao
        return(statusResponse)
      }
    )
  )

  # Retorna sem valor quando o servidor e encerrado
  return(invisible(NULL))
}
####
## Fim
#
