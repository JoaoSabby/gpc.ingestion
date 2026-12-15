PublishMonitorPlan <- function(){

  ## Identifica a tabela e o mes da carga em andamento
  LoggerPipelineBlock("Identifica a tabela e o mes da carga em andamento")
  ingestionTable <- ConfigGet("ingestion_table")

  ## Le os passos do pipeline com fase, etapa e funcao, na ordem das fases
  LoggerPipelineBlock("Le os passos do pipeline com fase, etapa e funcao, na ordem das fases")

  # Pasta das funcoes do projeto do _targets.R
  dirFunctions <- file.path(dirname(tar_path_script()), "Funcoes")

  # Passos de todas as fases
  pipelineSteps <- ReadPipelineSteps(dirFunctions)

  ## Le as dependencias de cada passo: os targets citados no comando do no
  LoggerPipelineBlock("Le as dependencias de cada passo: os targets citados no comando do no")

  # Arquivos das fases do pipeline
  phaseFiles <- file.path(dirFunctions, paste0("BuildPipeline", unique(pipelineSteps$PHASE), ".R"))

  # Comando de cada no, lido da chamada do tar_plan no corpo da funcao da fase
  nodeCommands <- map(
    .x = phaseFiles,
    .f = function(phaseFile){

      # Corpo da funcao da fase
      phaseBody <- as.list(parse(phaseFile)[[1L]][[3L]][[3L]])

      # Atribuicao cujo valor e a chamada do tar_plan
      planAssign <- Find(
        f = function(phaseStatement){
          is.call(phaseStatement) && identical(phaseStatement[[1L]], as.name("<-")) &&
            is.call(phaseStatement[[3L]]) &&
            identical(phaseStatement[[3L]][[1L]], as.name("tar_plan"))
        },
        x = phaseBody
      )

      # Nos do tar_plan, nomeados pelo target
      planNodes <- as.list(planAssign[[3L]])[-1L]

      # Retorna os comandos dos nos da fase
      return(planNodes)
    }
  ) |>
    list_flatten()

  # Targets citados no comando de cada no que sao passos do pipeline
  stepDepends <- map(
    .x = nodeCommands[pipelineSteps$STEP],
    .f = function(nodeCommand) I(intersect(all.vars(nodeCommand), pipelineSteps$STEP))
  )

  ## Monta o plano do monitor com a carga, os servicos, as fontes e os passos
  LoggerPipelineBlock("Monta o plano do monitor com a carga, os servicos, as fontes e os passos")

  # Passos no formato do plano
  planSteps <- tibble(
    STEP = pipelineSteps$STEP,
    OPERATION = pipelineSteps$STEP_FUNCTION,
    PHASE = pipelineSteps$PHASE,
    STAGE = pipelineSteps$STAGE,
    DEPENDS = unname(stepDepends)
  )

  # Plano lido pelo monitor; os servicos do config.yaml viram uma linha por servico, qualquer
  # que seja a forma lida do YAML
  monitorPlan <- list(
    PLAN_VERSION = 1L,
    RUN = ConfigGet("ingest_run_id"),
    PROCESS = ConfigGet("ingest_process"),
    PIPELINE = ingestionTable$TABLE_CODE,
    DETAIL = as.character(ingestionTable$DATA_REFERENCIA),
    STORE = normalizePath(tar_path_store()),
    WORKERS = ConfigGet("ingestion_workers"),
    SERVICES = bind_rows(ConfigGet("monitor_services")),
    SOURCES = list(
      ADAPTER = "targets",
      LOGGER = "logger/pipeline.log",
      TELEMETRY = "telemetry"
    ),
    STEPS = planSteps
  )

  ## Grava o plano com nome temporario e renomeia, para o monitor nao ler o arquivo incompleto
  LoggerPipelineBlock(
    "Grava o plano com nome temporario e renomeia, para o monitor nao ler o arquivo incompleto"
  )

  # Arquivo do plano lido pelo Voila, do config.yaml
  planFile <- ConfigGet("voila_pipeline_plan_file")

  # Pasta do plano, criada quando ausente
  dir.create(
    path = dirname(planFile),
    showWarnings = FALSE,
    recursive = TRUE
  )

  # Arquivo temporario na mesma pasta
  planTemp <- paste0(planFile, ".tmp")

  # Grava o plano no arquivo temporario
  write_json(
    x = monitorPlan,
    path = planTemp,
    auto_unbox = TRUE,
    pretty = TRUE,
    dataframe = "rows"
  )

  # Troca o arquivo temporario pelo plano
  isRenamed <- file.rename(
    from = planTemp,
    to = planFile
  )

  # Interrompe quando a troca falha
  if(!isRenamed){
    cli_abort("Não foi possível gravar o plano do monitor em {.path {planFile}}.")
  }

  ## Monta o retorno com a carga e o arquivo do plano
  monitorPlanFile <- tibble(
    TABLE_CODE = ingestionTable$TABLE_CODE,
    DATA_REFERENCIA = as_date(ingestionTable$DATA_REFERENCIA),
    PLAN_FILE = planFile
  )

  # Retorna a carga e o arquivo do plano
  return(monitorPlanFile)
}
####
## Fim
#
