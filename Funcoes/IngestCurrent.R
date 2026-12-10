IngestCurrent <- function(dataReferencia = NULL, eventReason = "NEW_MONTH", reasonText = NULL){

  ## Configuracao do projeto e trava contra execucoes simultaneas
  pipelineConfig <- ConfigPipeline()
  lockPath <- CreatePipelineLock(
    lockDescription = "IngestCurrent",
    lockPath = file.path(pipelineConfig$path_store, "pipeline.lock")
  )
  on.exit(unlink(lockPath, recursive = TRUE), add = TRUE)

  ## Mes corrente: o informado ou o mais antigo na entrada
  if(is.null(dataReferencia)){
    dataReferencia <- DefineCurrentReferenceDate(pipelineConfig)
  }
  dataReferencia <- as.Date(dataReferencia)
  taskRunId <- GenerateUUIDv7()
  cli_inform("IngestCurrent do mes {format(dataReferencia, '%Y-%m')}; execucao {taskRunId}.")

  ## Tabelas qualificadas com o ZIP do mes na entrada
  ingestionTableList <- ListIngestionTables(dataReferencia, pipelineConfig)
  loadUnits <- split(ingestionTableList, seq_len(nrow(ingestionTableList)))

  ## Painel de acompanhamento no modo visual, encerrado ao fim da task
  monitorProcess <- StartIngestionMonitor(
    ingestionTableList, sprintf("IngestCurrent %s", format(dataReferencia, "%Y-%m")), pipelineConfig
  )
  on.exit(StopPipelineMonitor(monitorProcess), add = TRUE)

  ## Processa as tabelas em paralelo; cada processo carrega as funcoes do projeto
  daemons(min(pipelineConfig$ingestion_workers, length(loadUnits)))
  on.exit(daemons(0), add = TRUE)
  everywhere(
    {
      setwd(projectDir)
      source("_Setup.R")
    },
    projectDir = getwd()
  )
  ingestionResults <- mirai_map(
    loadUnits,
    function(loadUnit){
      IngestTableMonth(loadUnit, "CURRENT", eventReason, reasonText, taskRunId, pipelineConfig)
    },
    eventReason = eventReason,
    reasonText = reasonText,
    taskRunId = taskRunId,
    pipelineConfig = pipelineConfig
  )[.stop]
  ingestionResults <- do.call(rbind, ingestionResults)

  ## Painel de acompanhamento com todo o historico, gerado tambem quando ha falha
  CreateIngestionDashboard(ingestionResults, taskRunId, pipelineConfig)

  ## Relatorio final; com todas as tabelas concluidas, os ZIPs vao para o backup
  ShowIngestionReport(ingestionResults)
  ArchiveCurrentSourceZips(dataReferencia, pipelineConfig)

  invisible(ingestionResults)
}
####
## Fim
#
