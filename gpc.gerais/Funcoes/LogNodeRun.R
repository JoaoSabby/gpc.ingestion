#' @title Registrar a telemetria de um passo do pipeline
#'
#' @usage
#' LogNodeRun(nodeCommand)
#'
#' @description
#' `r lifecycle::badge("homologado")`
#'
#' Envolve o comando de um passo do `targets` com o registro de consumo de CPU e memória
#' do `autometric`, em um arquivo por passo dentro do store.
#'
#' @details
#' Aplicada a todos os passos por `tarchetypes::tar_hook_outer()`, no `_targets.R`; nenhuma
#' outra função chama o `autometric`. O arquivo é
#' `<store>/telemetry/<passo>_<AAAAMMDDTHHMMSS>.log`, com leitura a cada 1 segundo, e o
#' nome do passo identifica o processo em cada linha. O registro é encerrado no
#' `on.exit()`, inclusive quando o passo falha. Passos com menos de 1 segundo não geram
#' linhas.
#'
#' @section Estrutura da Função:
#' `r flow_embed(flow_view(LogNodeRun, prefix = "##", code = FALSE,
#'   narrow = TRUE), "LogNodeRun_fluxo")`
#'
#' @section Funções Chamadas:
#' `r flow_embed(flow_view_deps(LogNodeRun, max_depth = 2,
#'   show_imports = "packages", lines = FALSE), "LogNodeRun_dependencias")`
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
#' @seealso \code{\link[tarchetypes]{tar_hook_outer}}
#'
#' @references
#' autometric: Background Resource Logging. \url{https://wlandau.github.io/autometric/}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' tarchetypes::tar_hook_outer(hook = LogNodeRun(.x))
#' }
#'
#' @importFrom autometric log_start log_stop
#' @importFrom targets tar_name tar_path_store
#'
#' @export
LogNodeRun <- function(nodeCommand){

  ## Monta o arquivo de telemetria do passo dentro do store

  # Nome do passo em execucao
  nodeName <- tar_name()

  # Pasta da telemetria no store
  pathTelemetry <- file.path(tar_path_store(), "telemetry")

  # Garante a pasta
  dir.create(
    path         = pathTelemetry,
    recursive    = TRUE,
    showWarnings = FALSE
  )

  # Arquivo do passo com o instante de inicio
  fileTelemetry <- file.path(
    pathTelemetry,
    paste0(nodeName, "_", str_remove_all(format_ISO8601(Sys.time()), "[-:]"), ".log")
  )

  ## Inicia o registro e garante o encerramento, mesmo com erro no passo
  log_start(
    path    = fileTelemetry,
    seconds = 1,
    pids    = set_names(Sys.getpid(), nodeName)
  )
  on.exit(log_stop(), add = TRUE)

  ## Avalia o comando do passo
  nodeResult <- nodeCommand

  # Retorna o valor devolvido pelo comando do passo
  return(nodeResult)
}
####
## Fim
#
