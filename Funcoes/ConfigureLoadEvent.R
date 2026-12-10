ConfigureLoadEvent <- function(loadEvent, pipelineConfig){

  ## Store proprio do evento: tabela, mes e identificador
  storePath <- file.path(
    pipelineConfig$path_store, loadEvent$TABLE_CODE, format(loadEvent$DATA_REFERENCIA, "%Y%m"),
    loadEvent$ID_DI_LOAD_EVENT
  )
  contextFile <- file.path(storePath, "ingestion_context.yaml")

  ## Evento retomado mantem o contexto ja gravado
  if(file.exists(contextFile)){
    return(contextFile)
  }

  ## Grava o contexto lido pelo pipeline
  dir.create(storePath, recursive = TRUE, showWarnings = FALSE)
  ingestionContext <- list(
    ID_DI_LOAD_EVENT = loadEvent$ID_DI_LOAD_EVENT,
    TASK_RUN_ID = loadEvent$TASK_RUN_ID,
    TABLE_CODE = loadEvent$TABLE_CODE,
    TABLE_NAME = loadEvent$TABLE_NAME,
    BATCH_NUM = loadEvent$BATCH_NUM,
    LOAD_MODE = loadEvent$LOAD_MODE,
    DATA_REFERENCIA = format(loadEvent$DATA_REFERENCIA),
    SOURCE_KIND = loadEvent$SOURCE_KIND,
    SOURCE_ZIP = loadEvent$SOURCE_ZIP,
    EVENT_REASON = loadEvent$EVENT_REASON,
    PATH_EXTRACT = file.path(storePath, "extract"),
    MAX_REJECTED_PCT = ifelse(
      is.na(pipelineConfig$max_rejected_pct), -1, pipelineConfig$max_rejected_pct
    ),
    ENUM_MAX_DISTINCT = pipelineConfig$enum_max_distinct,
    TOP_VALUES_N = pipelineConfig$top_values_n
  )
  write_yaml(ingestionContext, contextFile)

  contextFile
}
####
## Fim
#
