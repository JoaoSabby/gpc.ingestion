IngestBackup <- function(tableName, dataReferencia = NULL, eventReason = "HISTORY_LOAD",
                         reasonText = NULL){

  ## Valida a tabela
  if(!is.character(tableName) || length(tableName) != 1L || !nzchar(tableName)){
    cli_abort("{.arg tableName} deve ser o nome de uma tabela.", call = caller_env())
  }

  ## Configuracao do projeto e trava contra execucoes simultaneas
  pipelineConfig <- ConfigPipeline()
  lockPath <- CreatePipelineLock(
    lockDescription = sprintf("IngestBackup %s", tableName),
    lockPath = file.path(pipelineConfig$path_store, "pipeline.lock")
  )
  on.exit(unlink(lockPath, recursive = TRUE), add = TRUE)
  taskRunId <- GenerateUUIDv7()

  ## Meses do backup da tabela, em ordem
  backupMonthList <- ListBackupMonths(tableName, dataReferencia, pipelineConfig)
  cli_inform(
    "IngestBackup de {.val {tableName}}: {nrow(backupMonthList)} mes{?es}; execucao {taskRunId}."
  )

  ## Painel de acompanhamento no modo visual, encerrado ao fim da task
  monitorProcess <- StartIngestionMonitor(
    backupMonthList, sprintf("IngestBackup %s", tableName), pipelineConfig
  )
  on.exit(StopPipelineMonitor(monitorProcess), add = TRUE)

  ## Um mes por vez, na ordem; a falha de um mes interrompe os seguintes
  ingestionResults <- Reduce(
    function(previousResults, monthIndex){
      if(any(previousResults$LOAD_STATUS == "FAIL")){
        return(previousResults)
      }
      rbind(previousResults, IngestTableMonth(
        backupMonthList[monthIndex, , drop = FALSE], "BACKUP", eventReason, reasonText, taskRunId,
        pipelineConfig
      ))
    },
    seq_len(nrow(backupMonthList)),
    NULL
  )

  ## Painel de acompanhamento com todo o historico, gerado tambem quando ha falha
  CreateIngestionDashboard(ingestionResults, taskRunId, pipelineConfig)

  ## Relatorio final
  ShowIngestionReport(ingestionResults)
}
####
## Fim
#
