RunPipeline <- function(ingestionTable){

  ## Encerra sem processar a tabela que ja tem manifesto no mes

  # Se ja processou a tabela
  if(IsIngestionTableLoaded(ingestionTable)){

    # Carrega informacoes para marcar o skip
    skippedResult <- tibble(
      TABLE_CODE       = ingestionTable$TABLE_CODE,
      DATA_REFERENCIA  = as.character(ingestionTable$DATA_REFERENCIA),
      LOAD_STATUS      = "SKIPPED",
      LOADED_ROW_COUNT = NA_integer64_,
      MESSAGE          = "Mês já carregado"
    )

    # Retorna que para a tabela o processo ja estava pronto
    return(skippedResult)
  }

  ## Grava a tabela a processar, lida pelos nos do pipeline em outros processos
  ConfigSet(
    configKey   = "ingestion_table",
    configValue = ingestionTable
  )

  ## Apaga o store anterior da tabela no mes, pois toda execucao comeca do zero
  tar_destroy(
    destroy = "all",
    ask     = FALSE,
    store   = ingestionTable$STORE_PIPELINE
  )

  ## Cria a pasta do log do pipeline no store, antes de os nos gravarem nela
  dir.create(
    path      = file.path(ingestionTable$STORE_PIPELINE, "logger"),
    recursive = TRUE
  )

  ## Executa o pipeline no store da tabela e mes

  # O erro de um no vira falha da tabela, com a mensagem no resultado, e as demais
  # tabelas seguem; sem erro, a mensagem fica NULL
  pipelineResult <- tryCatch(
    expr = tar_make(
      script   = "/soft/bdq/link/ufrgs/gpc.ingestion/_targets.R",
      store    = ingestionTable$STORE_PIPELINE,
      reporter = "balanced",
      use_crew = TRUE
    ),
    error = function(pipelineError) conditionMessage(pipelineError)
  )

  ## Le o resultado da tabela no Oracle
  ingestionResult <- ReadIngestionResult(
    ingestionTable = ingestionTable,
    pipelineResult = pipelineResult
  )

  # Retorna o resultado da tabela no mes
  return(ingestionResult)
}
####
## Fim
#
