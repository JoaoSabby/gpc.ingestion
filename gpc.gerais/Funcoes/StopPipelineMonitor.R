#' @title Encerrar o painel de monitoramento do pipeline
#'
#' @usage
#' StopPipelineMonitor(monitorProcess, graceSeconds = 3)
#'
#' @description
#' Espera uma leitura final da página e encerra o processo do servidor do painel.
#'
#' @details
#' Sem painel aberto (\code{monitorProcess} nulo), nada é feito. Com o processo vivo, a
#' função espera \code{graceSeconds} segundos antes de encerrá-lo, para que a página
#' mostre a situação final.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(StopPipelineMonitor, code = FALSE), "StopPipelineMonitor")`
#'
#' @param monitorProcess Objeto \code{r_process} devolvido por
#'   \code{\link{StartPipelineMonitor}}, ou \code{NULL}.
#' @param graceSeconds Número de segundos de espera antes do encerramento (padrão
#'   \code{3}).
#'
#' @return \code{invisible(NULL)}.
#'
#' @seealso \code{\link{StartPipelineMonitor}}
#'
#' @references
#' callr: Call R from R. \url{https://callr.r-lib.org/}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' StopPipelineMonitor(monitorProcess = monitorProcess)
#' }
#'
#' @export
StopPipelineMonitor <- function(monitorProcess, graceSeconds = 3){

  ## Sem painel aberto, nada a encerrar
  if(is.null(monitorProcess)){
    return(invisible(NULL))
  }

  ## Espera uma leitura final da pagina antes de encerrar o servidor
  if(monitorProcess$is_alive()){
    Sys.sleep(graceSeconds)
  }

  ## Encerra o processo do servidor
  monitorProcess$kill()

  # Retorna sem valor
  return(invisible(NULL))
}
####
## Fim
#
