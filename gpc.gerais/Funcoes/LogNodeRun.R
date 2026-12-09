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
#' `<store>/telemetry/<passo>_<AAAAMMDD_HHMMSS>.log`, com leitura a cada 1 segundo, e o
#' nome do passo identifica o processo em cada linha. O registro é encerrado no
#' `on.exit()`, inclusive quando o passo falha. Passos com menos de 1 segundo não geram
#' linhas. Sem o pacote `autometric`, a função para com erro, para não rodar sem
#' registro.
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
#' @importFrom cli cli_abort
#'
#' @export
LogNodeRun <- function(nodeCommand){

  ## Exige o pacote de telemetria
  if(!requireNamespace("autometric", quietly = TRUE)){
    cli::cli_abort("O pacote {.pkg autometric} é obrigatório para a telemetria.")
  }

  ## Arquivo de telemetria do passo dentro do store
  nodeName <- targets::tar_name()
  pathTelemetry <- file.path(targets::tar_path_store(), "telemetry")
  dir.create(pathTelemetry, recursive = TRUE, showWarnings = FALSE)
  fileTelemetry <- file.path(
    pathTelemetry,
    sprintf("%s_%s.log", nodeName, format(Sys.time(), "%Y%m%d_%H%M%S"))
  )

  ## Inicia o registro e garante o encerramento, mesmo com erro no passo
  autometric::log_start(
    path = fileTelemetry,
    seconds = 1,
    pids = stats::setNames(Sys.getpid(), nodeName)
  )
  on.exit(autometric::log_stop(), add = TRUE)

  ## Avalia o comando do passo
  nodeCommand
}
####
## Fim
#
