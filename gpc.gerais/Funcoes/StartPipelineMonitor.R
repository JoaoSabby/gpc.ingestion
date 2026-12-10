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
  callerEnv <- caller_env()
  unitColumns <- c("UNIT_LABEL", "UNIT_DETAIL", "STORE_GLOB")
  if(!is.data.frame(monitorUnits) || nrow(monitorUnits) == 0L ||
    !all(unitColumns %in% names(monitorUnits))){
    cli_abort("{.arg monitorUnits} deve ter linhas e as colunas {.field {unitColumns}}.",
      call = callerEnv)
  }
  if(!is_string(monitorTitle) || !is_string(unitTitle) || !is_string(visualHost)){
    cli_abort("{.arg monitorTitle}, {.arg unitTitle} e {.arg visualHost} devem ser textos.",
      call = callerEnv)
  }
  isValidPort <- is_scalar_integerish(visualPort) && !is.na(visualPort) &&
    visualPort >= 1024L && visualPort <= 65535L
  if(!isValidPort){
    cli_abort("{.arg visualPort} deve ser uma porta entre 1024 e 65535.", call = callerEnv)
  }
  pageFile <- file.path(dirAssets, "pipeline_monitor.html")
  if(!file.exists(pageFile)){
    cli_abort("Pagina do painel ausente: {.path {pageFile}}.", call = callerEnv)
  }

  ## A porta precisa estar livre: o servidor em segundo plano falharia sem aviso
  portCheck <- tryCatch(startServer(visualHost, visualPort, list()), error = function(portError){
    cli_abort("Porta {.val {visualPort}} indisponivel em {.val {visualHost}}.",
      parent = portError, call = callerEnv)
  })
  stopServer(portCheck)

  ## Plano do painel: unidades, passos das fases do pipeline e inicio do monitoramento
  pipelineSteps <- ReadPipelineSteps(dirFunctions)
  monitorPlan <- list(
    monitorHeader = list(title = monitorTitle, unitTitle = unitTitle, steps = pipelineSteps),
    monitorPage = paste(readLines(pageFile, warn = FALSE, encoding = "UTF-8"), collapse = "\n"),
    monitorUnits = monitorUnits[unitColumns],
    pipelineSteps = pipelineSteps,
    monitorStart = Sys.time()
  )

  ## Servidor em processo proprio, com as funcoes do painel levadas como argumento
  monitorProcess <- r_bg(
    function(monitorFunctions, monitorPlan, visualHost, visualPort){
      library(targets)
      library(httpuv)
      library(jsonlite)
      list2env(monitorFunctions, globalenv())
      ServePipelineMonitor(monitorPlan, visualHost, visualPort)
    },
    args = list(
      monitorFunctions = list(
        ServePipelineMonitor = ServePipelineMonitor,
        ReadPipelineProgress = ReadPipelineProgress
      ),
      monitorPlan = monitorPlan,
      visualHost = visualHost,
      visualPort = visualPort
    ),
    supervise = TRUE
  )

  ## Informa o endereco e o acesso remoto pelo tunel
  cli_inform(c(
    "Painel em {.url http://{visualHost}:{visualPort}}.",
    i = "Acesso remoto: {.code ssh -L {visualPort}:127.0.0.1:{visualPort} <servidor>}."
  ))
  monitorProcess
}
####
## Fim
#
