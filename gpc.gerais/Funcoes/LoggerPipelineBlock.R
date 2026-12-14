#' @title Registrar no log do pipeline o bloco em execução
#'
#' @usage
#' LoggerPipelineBlock(blockDescription, ...)
#'
#' @description
#' Grava no log do pipeline um registro \code{INFO} do bloco \code{##} em execução, com
#' a função que o executa (\code{OPERATION}), os argumentos da chamada
#' (\code{PARAMETERS}), a descrição do bloco (\code{BLOCK}) e os campos adicionais
#' informados.
#'
#' @details
#' Fora de um pipeline \code{targets} em execução (\code{tar_active()} falso), nada é
#' gravado. A função e os argumentos vêm da chamada da função que chama
#' \code{LoggerPipelineBlock}, por \code{match.call(sys.function(-1), sys.call(-1))};
#' os argumentos são gravados como escritos na chamada, sem avaliar seus valores. Uma
#' falha na gravação emite aviso por \code{cli_warn()} e o processo segue. O AGENTS.md
#' exige uma chamada logo após cada comentário \code{##} das funções do pipeline.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(LoggerPipelineBlock, code = FALSE), "LoggerPipelineBlock")`
#'
#' @param blockDescription Texto do comentário \code{##} do bloco.
#' @param ... Campos adicionais do registro, nomeados em maiúsculas (por exemplo,
#'   \code{TABLE_NAME = tableName}).
#'
#' @return \code{invisible(TRUE)} ao gravar, ou \code{FALSE} fora de um pipeline em
#'   execução.
#'
#' @seealso \code{\link{LoggerPipelineStart}}, \code{\link{LoggerPipelineQuery}},
#'   \code{\link{LoggerPipelineError}}
#'
#' @references
#' logger: A Lightweight, Modern and Flexible Logging Utility.
#' \url{https://daroczig.github.io/logger/}
#'
#' Wickham, H. (2019). Advanced R, 2nd ed., cap. 7 (Environments: call stacks). Chapman
#' and Hall/CRC. \url{https://adv-r.hadley.nz/environments.html}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' LoggerPipelineBlock(
#'   blockDescription = "Registra a carga no log do pipeline", TABLE_NAME = "TSTV01"
#' )
#' }
#'
#' @export
LoggerPipelineBlock <- function(blockDescription, ...){

  ## Registra somente dentro de um pipeline em execucao, onde o logger esta configurado
  if(!tar_active()){
    return(FALSE)
  }

  ## Identifica a funcao que executa o bloco

  # Chamada da funcao, com os argumentos pelo nome
  operationCall <- match.call(
    definition = sys.function(-1L),
    call = sys.call(-1L)
  )

  # Nome da funcao
  operationName <- deparse1(operationCall[[1L]])

  # Argumentos como escritos na chamada, sem avaliar seus valores
  operationParameters <- map(
    .x = as.list(operationCall)[-1L],
    .f = deparse1
  )

  ## Grava o registro do bloco; uma falha na gravacao avisa e o processo segue
  tryCatch(
    expr = log_info(
      OPERATION = operationName,
      PARAMETERS = operationParameters,
      BLOCK = blockDescription,
      ...
    ),
    error = function(loggerError){
      cli_warn("Falha ao gravar o registro do bloco no log: {conditionMessage(loggerError)}")
    }
  )

  # Retorna ao concluir o registro
  return(invisible(TRUE))
}
####
## Fim
#
