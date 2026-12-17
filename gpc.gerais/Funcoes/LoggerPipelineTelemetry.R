#' @title Registrar a telemetria de um passo do pipeline
#'
#' @usage
#' LoggerPipelineTelemetry(nodeCommand)
#'
#' @description
#' `r lifecycle::badge("homologado")`
#'
#' Envolve o comando de um passo do `targets` com o registro de consumo de CPU e memória
#' do `autometric`, em um arquivo por passo dentro do store.
#'
#' @details
#' Chamada pela \code{\link{HookOuterOperation}}, aplicada a todos os passos por
#' `tar_hook_outer()` na \code{\link{BuildPipeline}}, envolvendo
#' \code{\link{LoggerPipelineError}}; nenhuma outra função chama o `autometric`.
#' O arquivo é `<store>/telemetry/<passo>_<AAAAMMDDTHHMMSS>.log`, com leitura a cada
#' 1 segundo, e o nome do passo identifica o processo em cada linha. O registro é
#' encerrado no `on.exit()`, inclusive quando o passo falha. Passos com menos de 1 segundo
#' não geram linhas.
#'
#' @section Estrutura da Função:
#' `r flow_embed(flow_view(LoggerPipelineTelemetry, prefix = "##", code = FALSE,
#'   narrow = TRUE), "LoggerPipelineTelemetry_fluxo")`
#'
#' @section Funções Chamadas:
#' `r flow_embed(flow_view_deps(LoggerPipelineTelemetry, max_depth = 2,
#'   show_imports = "packages", lines = FALSE), "LoggerPipelineTelemetry_dependencias")`
#'
#' @section Ciclo de Vida:
#' Função em estágio homologado.
#'
#' @param nodeCommand Comando do passo. É avaliado dentro da função (avaliação tardia do
#'   argumento), depois que o registro começa.
#'
#' @returns O valor devolvido pelo comando do passo.
#'
#' @family Funções Gerais
#'
#' @seealso \code{\link{HookOuterOperation}}, \code{\link{LoggerPipelineError}}
#'
#' @references
#' autometric: Background Resource Logging. \url{https://wlandau.github.io/autometric/}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' nodeResult <- LoggerPipelineTelemetry(LoggerPipelineError(LoadSourceData(...)))
#' }
#'
#' @importFrom autometric log_start log_stop
#' @importFrom targets tar_name tar_path_store
#'
#' @export
LoggerPipelineTelemetry <- function(nodeCommand){

  ## Monta o arquivo de telemetria do passo dentro do store
  LoggerPipelineBlock("Monta o arquivo de telemetria do passo dentro do store")

  # Nome do passo em execucao
  nodeName <- tar_name()

  # Pasta da telemetria no store
  pathTelemetry <- file.path(tar_path_store(), "telemetry")

  # Garante a pasta
  DirCreate(pathTelemetry)

  # Instante de inicio do passo, sem os separadores de data e hora
  startedAt <- str_remove_all(
    string = format_ISO8601(Sys.time()),
    pattern = "[-:]"
  )

  # Arquivo do passo com o instante de inicio
  fileTelemetry <- file.path(
    pathTelemetry,
    paste0(nodeName, "_", startedAt, ".log")
  )

  ## Inicia o registro e garante o encerramento, mesmo com erro no passo
  LoggerPipelineBlock("Inicia o registro e garante o encerramento, mesmo com erro no passo")
  log_start(
    path = fileTelemetry,
    seconds = 1L,
    pids = set_names(
      x = Sys.getpid(),
      nm = nodeName
    )
  )
  on.exit(log_stop(), add = TRUE)

  ## Avalia o comando do passo
  LoggerPipelineBlock("Avalia o comando do passo")
  nodeResult <- nodeCommand

  # Retorna o valor devolvido pelo comando do passo
  return(nodeResult)
}
####
## Fim
#
