RunPipeline <- function(ingestionTable){

  ## Encerra sem processar a tabela que ja tem manifesto no mes

  # Tabela com entrega registrada no mes
  isLoaded <- IsIngestionTableLoaded(ingestionTable)

  # Resultado da tabela ja carregada
  if(isLoaded){
    ingestionResult <- tibble(
      TABLE_CODE       = ingestionTable$TABLE_CODE,
      DATA_REFERENCIA  = as.character(ingestionTable$DATA_REFERENCIA),
      LOAD_STATUS      = "SKIPPED",
      LOADED_ROW_COUNT = NA_real_,
      MESSAGE          = "Mês já carregado"
    )
    return(ingestionResult)
  }

  ## Grava a tabela a processar, lida pelos nos do pipeline em outros processos
  ConfigSet(
    configKey   = "ingestion_table",
    configValue = ingestionTable
  )

  ## Descarta o store anterior da tabela no mes, pois toda execucao comeca do zero
  unlink(ingestionTable$STORE_PIPELINE, recursive = TRUE)

  ## Executa o pipeline no store da tabela e mes

  # O erro de um no vira falha da tabela, com a mensagem no resultado, e as demais
  # tabelas seguem; sem erro, a mensagem fica NULL
  pipelineMessage <- tryCatch(
    expr = tar_make(
      script   = "/soft/bdq/link/ufrgs/gpc.ingestion/_targets.R",
      store    = ingestionTable$STORE_PIPELINE,
      reporter = "timestamp"
    ),
    error = function(pipelineError) conditionMessage(pipelineError)
  )

  ## Le o resultado da tabela no Oracle
  ingestionResult <- ReadIngestionResult(
    ingestionTable  = ingestionTable,
    pipelineMessage = pipelineMessage
  )

  # Retorna o resultado da tabela no mes
  return(ingestionResult)
}
####
## Fim
#
