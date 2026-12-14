#' @title Iniciar o painel de monitoramento do pipeline
#'
#' @usage
#' StartPipelineMonitor(
#'   monitorUnits, monitorTitle,
#'   unitTitle = "Execuções",
#'   visualHost = "127.0.0.1",
#'   visualPort = 8765L,
#'   dirFunctions = "Funcoes",
#'   dirAssets = "gpc.gerais/Recursos/pipeline_monitor"
#' )
#'
#' @description
#' Valida as unidades monitoradas, confere que a porta está livre, monta o plano do
#' painel com os passos do pipeline e inicia, em processo próprio, o servidor da
#' página.
#'
#' @details
#' As unidades devem ser tabela com linhas e com as colunas exigidas; títulos e
#' endereço devem ser texto; a porta deve ser um inteiro entre 1024 e 65535; e a página
#' do painel deve existir em \code{dirAssets}. A porta é testada com um servidor
#' provisório, pois o servidor em segundo plano falharia sem aviso. Os passos vêm de
#' \code{\link{ReadPipelineSteps}}. O servidor (\code{\link{ServePipelineMonitor}})
#' roda por \code{r_bg()} do \code{callr}, com as funções do painel levadas como
#' argumento. Ao final, a função informa o endereço e o acesso remoto pelo túnel. A
#' \code{\link{IngestCurrent}} abre o painel quando \code{monitorProcess = TRUE}.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(StartPipelineMonitor, code = FALSE), "StartPipelineMonitor")`
#'
#' @param monitorUnits \code{tibble} das unidades monitoradas, com rótulo, detalhe e
#'   \code{STORE_PIPELINE}.
#' @param monitorTitle Texto do título do painel.
#' @param unitTitle Texto do título das unidades (padrão \code{"Execuções"}).
#' @param visualHost Texto com o endereço de escuta (padrão \code{"127.0.0.1"}).
#' @param visualPort Inteiro com a porta de escuta (padrão \code{8765L}).
#' @param dirFunctions Texto com a pasta das funções do projeto (padrão
#'   \code{"Funcoes"}).
#' @param dirAssets Texto com a pasta da página e dos recursos do painel.
#'
#' @return Objeto \code{r_process} do \code{callr} com o processo do servidor.
#'
#' @seealso \code{\link{StopPipelineMonitor}}, \code{\link{ServePipelineMonitor}},
#'   \code{\link{ReadPipelineProgress}}
#'
#' @references
#' callr: Call R from R. \url{https://callr.r-lib.org/}
#'
#' httpuv: HTTP and WebSocket Server Library.
#' \url{https://cran.r-project.org/package=httpuv}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' monitorProcess <- StartPipelineMonitor(
#'   monitorUnits = monitorUnits,
#'   monitorTitle = "IngestCurrent"
#' )
#' }
#'
#' @export
StartPipelineMonitor <- function(
  monitorUnits,
  monitorTitle,
  unitTitle = "Execuções",
  visualHost = "127.0.0.1",
  visualPort = 8765L,
  dirFunctions = "Funcoes",
  dirAssets = "gpc.gerais/Recursos/pipeline_monitor"
){

  ## Valida os argumentos

  # Colunas exigidas das unidades monitoradas
  unitColumns <- c("UNIT_LABEL", "UNIT_DETAIL", "STORE_PIPELINE")

  # Unidades em tabela com linhas
  hasUnits <- is.data.frame(monitorUnits) && nrow(monitorUnits) > 0L

  # Todas as colunas exigidas presentes
  hasUnitColumns <- all(unitColumns %in% names(monitorUnits))

  # Interrompe quando as unidades sao invalidas
  if(!hasUnits || !hasUnitColumns){
    cli_abort(
      "{.arg monitorUnits} deve ter linhas e as colunas {.field {unitColumns}}.",
      call = caller_env()
    )
  }

  # Titulos e endereco informados como texto
  isTextArgs <- is_string(monitorTitle) && is_string(unitTitle) && is_string(visualHost)

  # Interrompe quando algum titulo ou o endereco nao e texto
  if(!isTextArgs){
    cli_abort(
      "{.arg monitorTitle}, {.arg unitTitle} e {.arg visualHost} devem ser textos.",
      call = caller_env()
    )
  }

  # Porta como um unico inteiro
  isIntegerPort <- is_scalar_integerish(visualPort) && !is.na(visualPort)

  # Porta na faixa de usuario
  isUserPort <- isIntegerPort && visualPort >= 1024L && visualPort <= 65535L

  # Interrompe quando a porta e invalida
  if(!isUserPort){
    cli_abort("{.arg visualPort} deve ser uma porta entre 1024 e 65535.", call = caller_env())
  }

  # Pagina do painel
  pageFile <- file.path(dirAssets, "pipeline_monitor.html")

  # Interrompe quando a pagina nao existe
  if(!file.exists(pageFile)){
    cli_abort("Página do painel ausente: {.path {pageFile}}.", call = caller_env())
  }

  ## Confere se a porta esta livre, pois o servidor em segundo plano falharia sem aviso

  # Ambiente da chamada, para o erro apontar a funcao chamadora
  callerEnv <- caller_env()

  # Abre um servidor de teste na porta; a falha diz que a porta esta ocupada
  portCheck <- tryCatch(
    expr = startServer(
      host = visualHost,
      port = visualPort,
      app  = list()
    ),
    error = function(portError){
      cli_abort(
        "Porta {.val {visualPort}} indisponível em {.val {visualHost}}.",
        parent = portError,
        call = callerEnv
      )
    }
  )

  # Fecha o servidor de teste
  stopServer(portCheck)

  ## Monta o plano do painel

  # Passos das fases do pipeline
  pipelineSteps <- ReadPipelineSteps(
    dirFunctions = dirFunctions
  )

  # Cabecalho, pagina, unidades, passos e inicio do monitoramento
  monitorPlan <- list(
    monitorHeader = list(
      title     = monitorTitle,
      unitTitle = unitTitle,
      steps     = pipelineSteps
    ),
    monitorPage = str_flatten(
      string   = readLines(pageFile, warn = FALSE, encoding = "UTF-8"),
      collapse = "\n"
    ),
    monitorUnits  = select(monitorUnits, all_of(unitColumns)),
    pipelineSteps = pipelineSteps,
    monitorStart  = Sys.time()
  )

  ## Inicia o servidor em processo proprio, com as funcoes do painel levadas como argumento
  monitorProcess <- r_bg(
    func = function(monitorFunctions, monitorPlan, visualHost, visualPort){

      # Pacotes usados pelas funcoes do painel
      pacman::p_load(
        char = c("targets", "httpuv", "jsonlite", "dplyr", "purrr", "collapse", "data.table",
          "rlang"),
        install = FALSE
      )

      # Funcoes do painel no ambiente global do processo
      list2env(monitorFunctions, globalenv())

      # Atende as requisicoes ate o processo ser encerrado
      ServePipelineMonitor(
        monitorPlan = monitorPlan,
        visualHost  = visualHost,
        visualPort  = visualPort
      )
    },
    args = list(
      monitorFunctions = list(
        ServePipelineMonitor = ServePipelineMonitor,
        ReadPipelineProgress = ReadPipelineProgress
      ),
      monitorPlan = monitorPlan,
      visualHost  = visualHost,
      visualPort  = visualPort
    ),
    supervise = TRUE
  )

  ## Informa o endereco e o acesso remoto pelo tunel
  sshTunnel <- paste0("ssh -L ", visualPort, ":127.0.0.1:", visualPort, " <servidor>")

  # Endereco do painel
  monitorUrl <- paste0("http://", visualHost, ":", visualPort)

  # Informa o endereco e o tunel
  cli_inform("Painel em {.url {monitorUrl}}; acesso remoto: {.code {sshTunnel}}.")

  # Retorna o processo do servidor, encerrado pela task com StopPipelineMonitor
  return(monitorProcess)
}
####
## Fim
#
