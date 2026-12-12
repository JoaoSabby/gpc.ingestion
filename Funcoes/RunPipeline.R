RunPipeline <- function(ingestionTable){

  ## Define o evento da tabela no mes
  loadEvent <- DefineLoadEvent(ingestionTable)

  ## Encerra sem processar o mes ja carregado

  # Resultado da tabela sem evento: mes ja carregado
  if(nrow(loadEvent) == 0L){
    ingestionResult <- tibble(
      TABLE_CODE       = ingestionTable$TABLE_CODE,
      DATA_REFERENCIA  = as.character(ingestionTable$DATA_REFERENCIA),
      ID_DI_LOAD_EVENT = NA_character_,
      LOAD_STATUS      = "SKIPPED",
      LOADED_ROW_COUNT = NA_real_,
      MESSAGE          = "Mês já carregado"
    )
    return(ingestionResult)
  }

  ## Grava o evento a processar, lido pelos nos do pipeline em outros processos
  ConfigSet(
    configKey   = "load_event",
    configValue = loadEvent
  )

  ## Descarta o store de evento anterior da tabela no mes

  # Evento novo: criado nesta execucao; o evento retomado mantem a execucao de origem
  isNewEvent <- loadEvent$TASK_RUN_ID == ConfigGet("event_run_id")

  # Remove o store do evento anterior, pois os resultados guardados apontam para tabelas
  # de trabalho ja removidas; so o evento retomado aproveita o store
  if(isNewEvent){
    unlink(ingestionTable$STORE_PIPELINE, recursive = TRUE)
  }

  ## Executa o pipeline do evento no store da tabela e mes

  # O erro de um no vira falha da tabela, com a mensagem no resultado, e as demais
  # tabelas da task seguem; sem erro, a mensagem fica NULL
  pipelineMessage <- tryCatch(
    expr = tar_make(
      script   = "/soft/bdq/link/ufrgs/gpc.ingestion/_targets.R",
      store    = ingestionTable$STORE_PIPELINE,
      reporter = "timestamp"
    ),
    error = function(pipelineError) conditionMessage(pipelineError)
  )

  ## Le o resultado do evento no Oracle
  ingestionResult <- ReadIngestionResult(
    loadEvent       = loadEvent,
    pipelineMessage = pipelineMessage
  )

  # Retorna o resultado da tabela no mes
  return(ingestionResult)
}
####
## Fim
#
