RunPipeline <- function(ingestionTable, pipelineConfig){

  ## Define o evento da tabela no mes
  loadEvent <- DefineLoadEvent(
    ingestionTable = ingestionTable,
    pipelineConfig = pipelineConfig
  )

  # Sem evento, o mes da tabela ja esta carregado e nao e processado
  if(nrow(loadEvent) == 0L){
    ingestionResult <- tibble(
      TABLE_CODE = ingestionTable$TABLE_CODE,
      DATA_REFERENCIA = as.character(ingestionTable$DATA_REFERENCIA),
      ID_DI_LOAD_EVENT = NA_character_,
      LOAD_STATUS = "SKIPPED",
      LOADED_ROW_COUNT = NA_real_,
      MESSAGE = "Mes ja carregado"
    )
    return(ingestionResult)
  }

  ## Grava a configuracao e o evento, lidos pelos nos do pipeline em outros processos

  # Chaves da configuracao do projeto
  walk2(
    .x = names(pipelineConfig),
    .y = pipelineConfig,
    .f = ConfigSet
  )

  # Evento a processar
  ConfigSet("load_event", loadEvent)

  ## Descarta o store de evento anterior da tabela no mes

  # Arquivo do contexto gravado no store
  contextFile <- file.path(ingestionTable$STORE_PIPELINE, "objects", "ingestionContext")

  # Evento gravado no store; vazio quando o store ainda nao existe
  storedEventId <- NA_character_
  if(file.exists(contextFile)){
    storedEventId <- readRDS(contextFile)$ID_DI_LOAD_EVENT
  }

  # Store de outro evento: os resultados guardados apontam para tabelas de trabalho ja
  # removidas, por isso so o evento retomado aproveita o store
  isOtherEvent <- !identical(storedEventId, loadEvent$ID_DI_LOAD_EVENT)

  # Remove o store de outro evento
  if(isOtherEvent){
    unlink(ingestionTable$STORE_PIPELINE, recursive = TRUE)
  }

  ## Executa o pipeline do evento no store da tabela e mes; o erro de um no vira falha da
  ## tabela, com a mensagem no resultado, e as demais tabelas da task seguem
  pipelineMessage <- tryCatch(
    expr = {
      tar_make(
        script = "_targets.R",
        store = ingestionTable$STORE_PIPELINE,
        reporter = "timestamp"
      )
      ""
    },
    error = function(pipelineError) conditionMessage(pipelineError)
  )

  ## Le o resultado do evento no Oracle
  ingestionResult <- ReadIngestionResult(
    loadEvent = loadEvent,
    pipelineMessage = pipelineMessage
  )

  # Retorna o resultado da tabela no mes
  return(ingestionResult)
}
####
## Fim
#
