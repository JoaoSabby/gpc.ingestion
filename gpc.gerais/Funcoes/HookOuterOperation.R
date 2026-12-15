#' @title Envolver a chamada do nó com registro de erro e telemetria
#'
#' @usage
#' HookOuterOperation(nodeCommand)
#'
#' @description
#' Envolve a chamada da função do nó com \code{\link{LoggerPipelineError}}, que
#' registra o erro no log, e com \code{\link{LoggerPipelineTelemetry}}, que mede a
#' execução.
#'
#' @details
#' A chamada é capturada por \code{substitute()} e reescrita com \code{bquote()} na
#' forma \code{LoggerPipelineTelemetry(LoggerPipelineError(<chamada>))}, avaliada no
#' ambiente do nó. É aplicada a todos os nós por
#' \code{tar_hook_outer(HookOuterOperation(.x))} na \code{\link{BuildPipeline}}.
#'
#' Quando um nó anterior grava \code{ConfigSet("pipeline_concluded")} como \code{TRUE},
#' a chamada não é avaliada: o nó termina concluído e devolve
#' \code{tibble(PIPELINE_CONCLUDED = TRUE)}. Assim os nós seguintes carregam um valor e o
#' \code{tar_make()} termina sem erro, o que não ocorre com \code{tar_cancel()}, cujo
#' nó seguinte falha ao carregar a dependência.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(HookOuterOperation, code = FALSE), "HookOuterOperation")`
#'
#' @param nodeCommand Chamada da função do nó, recebida sem avaliação (\code{.x} do
#'   \code{tar_hook_outer()}).
#'
#' @return O valor devolvido pela função do nó ou, com o pipeline concluído,
#'   \code{tibble(PIPELINE_CONCLUDED = TRUE)}.
#'
#' @seealso \code{\link{HookBeforeOperation}}, \code{\link{LoggerPipelineError}},
#'   \code{\link{LoggerPipelineTelemetry}}
#'
#' @references
#' targets: tar_hook_outer.
#' \url{https://docs.ropensci.org/targets/reference/tar_hook_outer.html}
#'
#' Wickham, H. (2019). Advanced R, 2nd ed., cap. 19 (Quasiquotation). Chapman and
#' Hall/CRC. \url{https://adv-r.hadley.nz/quasiquotation.html}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' tar_hook_outer(targets = pipelinePhases, hook = HookOuterOperation(.x))
#' }
#'
#' @export
HookOuterOperation <- function(nodeCommand){

  ## Dispensa o no quando um no anterior marcou o pipeline como concluido: o no termina
  ## concluido sem executar e devolve so a marca, para os nos seguintes carregarem o valor
  LoggerPipelineBlock(paste(
    "Dispensa o no quando um no anterior marcou o pipeline como concluido: o no termina",
    "concluido sem executar e devolve so a marca, para os nos seguintes carregarem o valor"
  ))

  # Pipeline concluido por um no anterior
  isPipelineConcluded <- isTRUE(ConfigGet("pipeline_concluded"))

  # Valor do no dispensado
  if(isPipelineConcluded){
    nodeResult <- tibble(PIPELINE_CONCLUDED = TRUE)
    return(nodeResult)
  }

  ## Identifica a chamada da funcao do no
  LoggerPipelineBlock("Identifica a chamada da funcao do no")
  nodeCall <- substitute(nodeCommand)

  ## Executa a chamada com o registro de erro no log e a telemetria em volta
  LoggerPipelineBlock("Executa a chamada com o registro de erro no log e a telemetria em volta")
  nodeResult <- eval(
    expr = bquote(LoggerPipelineTelemetry(LoggerPipelineError(.(nodeCall)))),
    envir = parent.frame()
  )

  # Retorna o valor devolvido pela funcao do no
  return(nodeResult)
}
####
## Fim
#
