#' @title Ler a pilha de chamadas com arquivo, linha e parâmetros
#'
#' @usage
#' ReadCallStack()
#'
#' @description
#' Lê a pilha de chamadas ativa e devolve, para cada função do projeto, o nome, o arquivo
#' e a linha onde ela fez a chamada seguinte e o valor resumido de cada parâmetro, para o
#' campo \code{STACK} do log do pipeline.
#'
#' @details
#' Deve ser chamada dentro de um tratador que roda antes de a pilha ser desfeita, como o
#' de \code{try_fetch()} na \code{\link{LoggerPipelineError}}; dentro de
#' \code{tryCatch()} a pilha do erro já não existe.
#'
#' A pilha vem de \code{sys.calls()} e \code{sys.frames()}. Ficam só as funções do
#' projeto: nome em PascalCase, fora das famílias \code{LoggerPipeline*} e \code{Hook*} e
#' desta função. Cada nível tem:
#'
#' | Campo | Conteúdo |
#' | --- | --- |
#' | `OPERATION` | nome da função |
#' | `FILE` | arquivo da chamada seguinte, pelo `srcref` guardado pelo `tar_source()` |
#' | `LINE` | primeira linha da chamada seguinte no arquivo |
#' | `PARAMETERS` | valor resumido de cada parâmetro declarado, sem o `...` |
#'
#' Resumo de cada parâmetro, na ordem de teste:
#'
#' | Situação | Valor gravado |
#' | --- | --- |
#' | nome com `pass`, `senha`, `secret` ou `token` | `****` |
#' | argumento ainda não avaliado | expressão do argumento, sem avaliar |
#' | argumento não informado e sem padrão | `<ausente>` |
#' | data frame | `<classe n x m>` |
#' | vetor atômico de até 10 elementos | o valor, cortado em 1000 caracteres |
#' | demais objetos | `<classe[tamanho]>` |
#'
#' Sem `srcref` (função criada fora do `tar_source()`), `FILE` e `LINE` ficam ausentes.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(ReadCallStack, code = FALSE), "ReadCallStack")`
#'
#' @return Lista com um elemento por função do projeto, da mais externa para a mais
#'   interna, cada um uma lista com \code{OPERATION}, \code{FILE}, \code{LINE} e
#'   \code{PARAMETERS}.
#'
#' @seealso \code{\link{LoggerPipelineError}}
#'
#' @references
#' R Core Team. sys.parent: Functions to Access the Function Call Stack.
#' \url{https://stat.ethz.ch/R-manual/R-devel/library/base/html/sys.parent.html}
#'
#' Wickham, H. (2019). Advanced R, 2nd ed., cap. 7 (Environments) e 8 (Conditions).
#' Chapman and Hall/CRC. \url{https://adv-r.hadley.nz/}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' try_fetch(
#'   expr = LoadSourceData(workSchema = workSchema),
#'   error = function(nodeError){
#'     log_error(STACK = ReadCallStack())
#'     cli_abort("Falha no nó.", parent = nodeError)
#'   }
#' )
#' }
#'
#' @export
ReadCallStack <- function(){

  ## Le a pilha de chamadas ativa no momento do erro, da mais externa para a mais interna

  # Chamada de cada nivel da pilha
  stackCalls <- as.list(sys.calls())

  # Ambiente de cada nivel da pilha, com os parametros da funcao
  stackFrames <- sys.frames()

  ## Seleciona os niveis das funcoes do projeto

  # Nome da funcao de cada nivel
  callNames <- map_chr(
    .x = stackCalls,
    .f = function(stackCall) deparse1(stackCall[[1L]])
  )

  # Funcoes do projeto em PascalCase, fora das familias de log e de hooks e desta funcao
  isProjectCall <- str_detect(
    string = callNames,
    pattern = "^[A-Z][A-Za-z0-9_]*$"
  ) & !str_detect(
    string = callNames,
    pattern = "^(LoggerPipeline|Hook|ReadCallStack$)"
  )

  ## Monta cada nivel com a funcao e o valor dos parametros
  callStack <- map(
    .x = which(isProjectCall),
    .f = function(frameNumber){

      # Ambiente da funcao no nivel
      frameEnv <- stackFrames[[frameNumber]]

      # Parametros declarados da funcao, sem o ...; funcao sem parametros fica com vetor
      # vazio, pois names(NULL) e NULL e o set_names exige vetor
      parameterNames <- as.character(setdiff(
        x = names(formals(sys.function(frameNumber))),
        y = "..."
      ))

      # Valor resumido de cada parametro
      parameterValues <- map(
        .x = set_names(parameterNames),
        .f = function(parameterName){

          # Parametro de senha, que nunca vai para o log
          isSecret <- str_detect(
            string = parameterName,
            pattern = "(?i)pass|senha|secret|token"
          )

          # Senha nunca vai para o log
          if(isSecret){
            parameterValue <- "****"
            return(parameterValue)
          }

          # Argumento ainda nao avaliado
          isLazy <- env_binding_are_lazy(
            env = frameEnv,
            nms = parameterName
          )

          # Argumento ainda nao avaliado: registra a expressao, sem avaliar
          if(isLazy){
            parameterValue <- deparse1(do.call(
              what = substitute,
              args = list(as.name(parameterName), frameEnv)
            ))
            return(parameterValue)
          }

          # Argumento nao informado e sem valor padrao
          isAbsent <- is_missing(env_get(
            env = frameEnv,
            nm = parameterName
          ))

          # Argumento ausente: registra a marca, sem ler o valor
          if(isAbsent){
            parameterValue <- "<ausente>"
            return(parameterValue)
          }

          # Valor do argumento
          argumentValue <- env_get(
            env = frameEnv,
            nm = parameterName
          )

          # Tabela: classe e dimensao
          if(is.data.frame(argumentValue)){
            parameterValue <- paste0(
              "<", class(argumentValue)[[1L]], " ", nrow(argumentValue), " x ",
              ncol(argumentValue), ">"
            )
            return(parameterValue)
          }

          # Vetor atomico curto: o proprio valor, cortado em 1000 caracteres
          if(is.atomic(argumentValue) && (length(argumentValue) <= 10L)){
            parameterValue <- str_trunc(
              string = deparse1(argumentValue),
              width = 1000L,
              ellipsis = " [cortado]"
            )
            return(parameterValue)
          }

          # Demais objetos: classe e tamanho
          parameterValue <- paste0(
            "<", class(argumentValue)[[1L]], "[", length(argumentValue), "]>"
          )

          # Retorna o valor resumido do parametro
          return(parameterValue)
        }
      )

      ## Localiza no fonte a linha onde a funcao fez a chamada seguinte da pilha

      # Referencia ao fonte da chamada seguinte, guardada pelo tar_source
      callSrcref <- attr(
        x = stackCalls[[frameNumber + 1L]],
        which = "srcref"
      )

      # Sem referencia ao fonte, arquivo e linha ficam ausentes
      callFile <- NA_character_
      callLine <- NA_integer_

      # Com referencia, arquivo completo e primeira linha da chamada
      if(!is.null(callSrcref)){
        callFile <- getSrcFilename(
          x = callSrcref,
          full.names = TRUE
        )
        callLine <- callSrcref[[1L]]
      }

      # Nivel da pilha com a funcao, o arquivo, a linha e os parametros
      stackLevel <- list(
        OPERATION = callNames[[frameNumber]],
        FILE = callFile,
        LINE = callLine,
        PARAMETERS = parameterValues
      )

      # Retorna o nivel da pilha
      return(stackLevel)
    }
  )

  # Retorna os niveis das funcoes do projeto, do mais externo para o mais interno
  return(callStack)
}
####
## Fim
#
