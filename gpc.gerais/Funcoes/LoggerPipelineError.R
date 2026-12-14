#' @title Registrar no log o erro de um nó do pipeline
#'
#' @usage
#' LoggerPipelineError(nodeCommand)
#'
#' @description
#' Avalia o comando do nó e, se ele falhar, grava no log do pipeline um registro
#' \code{ERROR} com a função do nó (\code{OPERATION}) e a mensagem completa do erro
#' (\code{ERROR_MESSAGE}), repassando o mesmo erro ao \code{targets}.
#'
#' @details
#' O erro não é tratado: depois do registro, é relançado por \code{stop()}. Uma falha
#' na gravação do registro emite aviso por \code{cli_warn()}, para não encobrir o erro
#' do nó. É chamada pela \code{\link{HookOuterOperation}}, dentro de
#' \code{\link{LoggerPipelineTelemetry}}; as funções do pipeline não usam
#' \code{log_error()}.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(LoggerPipelineError, code = FALSE), "LoggerPipelineError")`
#'
#' @param nodeCommand Comando do nó, avaliado dentro da função (avaliação tardia do
#'   argumento).
#'
#' @return O valor devolvido pelo comando do nó.
#'
#' @seealso \code{\link{HookOuterOperation}}, \code{\link{LoggerPipelineTelemetry}},
#'   \code{\link{LoggerPipelineBlock}}
#'
#' @references
#' logger: A Lightweight, Modern and Flexible Logging Utility.
#' \url{https://daroczig.github.io/logger/}
#'
#' Wickham, H. (2019). Advanced R, 2nd ed., cap. 8 (Conditions). Chapman and Hall/CRC.
#' \url{https://adv-r.hadley.nz/conditions.html}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' nodeResult <- LoggerPipelineError(LoadSourceData(...))
#' }
#'
#' @export
LoggerPipelineError <- function(nodeCommand){

  ## Identifica a chamada da funcao do no, para o log registrar o passo que falhou
  LoggerPipelineBlock(
    "Identifica a chamada da funcao do no, para o log registrar o passo que falhou"
  )
  nodeCall <- substitute(nodeCommand)

  ## Avalia o comando do no e registra no log o erro que o interromper, sem trata-lo
  LoggerPipelineBlock(
    "Avalia o comando do no e registra no log o erro que o interromper, sem trata-lo"
  )
  nodeResult <- tryCatch(
    expr = nodeCommand,
    error = function(nodeError){

      # Registra o erro com a funcao do no e a mensagem completa, inclusive a causa; uma
      # falha na gravacao avisa, para nao encobrir o erro do no
      tryCatch(
        expr = log_error(
          OPERATION = deparse1(nodeCall[[1L]]),
          ERROR_MESSAGE = conditionMessage(nodeError)
        ),
        error = function(loggerError){
          cli_warn("Falha ao gravar o erro do nó no log: {conditionMessage(loggerError)}")
        }
      )

      # Repassa o mesmo erro ao targets
      stop(nodeError)
    }
  )

  # Retorna o valor devolvido pelo comando do no
  return(nodeResult)
}
####
## Fim
#
