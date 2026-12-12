IngestCurrent <- function(){

  ## Busca configuracoes iniciais do projeto
  pipelineConfig <- ConfigPipeline()

  ## Monta tabela de zips para processar
  zipFilesTable <- GenerateZipFilesTable(pipelineConfig)

  # Se nao possui zips para processar
  if(nrow(zipFilesTable) == 0L){
    return(FALSE)
  }

  ## Definicao do periodo corrente de ingestao
  pipelineConfig <- DefineIngestCurrent(
    pipelineConfig = pipelineConfig,
    zipFilesTable = zipFilesTable
  )

  ## Tabelas qualificadas com o ZIP do mes na entrada
  ingestionTableList <- ComposeIngestionTableList(
    pipelineConfig = pipelineConfig,
    zipFilesTable = zipFilesTable
  ) |>
    mutate(
      STORE_PIPELINE = file.path(pipelineConfig$path_store, TABLE_CODE, str_remove_all(pipelineConfig$data_referencia_edit, "-"))
    )

  # Arquivo de bloqueio
  lockPath <- CreateIngestionLock(
    lockDescription = "IngestCurrent",
    lockPath = file.path(pipelineConfig$path_store, "pipeline.lock")
  )
  on.exit(unlink(lockPath, recursive = TRUE), add = TRUE)

  ## Run ID da tarefa
  pipelineConfig$event_run_id <- GenerateUUIDv7()
  cli_inform("IngestCurrent do mes {pipelineConfig$data_referencia_edit}; execucao {pipelineConfig$event_run_id}.")

  ## Painel de acompanhamento no modo visual, encerrado ao fim da task
  monitorProcess <- StartPipelineMonitor(
    monitorUnits = tibble(
      UNIT_LABEL = ingestionTableList$TABLE_CODE,
      UNIT_DETAIL = pipelineConfig$data_referencia_edit,
      STORE_PIPELINE = ingestionTableList$STORE_PIPELINE
    ),
    monitorTitle = "Monitor de acompanhamento do processamento de ingestão",
    unitTitle = "Tabelas",
    visualHost = pipelineConfig$visual_host,
    visualPort = pipelineConfig$visual_port
  )

  # Adiciona na lista de encerramentos
  on.exit(StopPipelineMonitor(monitorProcess), add = TRUE)

  ## Processamento do pipeline de cada ingestao de tabela
  ingestionResults <- map(
    .x = split(ingestionTableList, seq_row(ingestionTableList)),
    .f = RunPipeline,
    pipelineConfig = pipelineConfig
  ) |>
    bind_rows()

  # Adiciona id do processamento completo
  ingestionResults$EVENT_RUN_ID <- pipelineConfig$event_run_id

  ## Dashboard com todo o historico, gerado tambem quando ha falha
  CreateIngestionDashboard(
    ingestionResults = ingestionResults
  )

  ## Relatorio final; com todas as tabelas concluidas, os ZIPs vao para o backup
  ShowIngestionReport(
    ingestionResults = ingestionResults
  )

  # Transfere zip em backup
  ArchiveCurrentSourceZips(
    dataReferencia = pipelineConfig$data_referencia,
    pipelineConfig = pipelineConfig
  )

  # Retorna resultdos do pipeline
  return(ingestionResults)
}
####
## Fim
#
