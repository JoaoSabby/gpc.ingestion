IngestCurrent <- function(){

  ## Limpa o armazenamento da configuracao
  ConfigReset()

  ## Grava as configuracoes iniciais do projeto
  ConfigPipeline()

  ## Monta tabela de zips para processar
  zipFilesTable <- GenerateZipFilesTable()

  # Se nao possui zips para processar
  if(nrow(zipFilesTable) == 0L){
    return(FALSE)
  }

  ## Definicao do periodo corrente de ingestao
  DefineIngestCurrent(zipFilesTable)

  ## Tabelas qualificadas com o ZIP do mes na entrada
  ingestionTableList <- ComposeIngestionTableList(zipFilesTable) |>
    mutate(
      STORE_PIPELINE = file.path(
        ConfigGet("path_store"),
        TABLE_CODE,
        str_remove_all(ConfigGet("data_referencia_edit"), "-")
      )
    )

  # Arquivo de bloqueio
  lockPath <- CreateIngestionLock(
    lockDescription = "IngestCurrent",
    lockPath = file.path(ConfigGet("path_store"), "pipeline.lock")
  )
  on.exit(unlink(lockPath, recursive = TRUE), add = TRUE)

  ## Run ID da tarefa

  # Identificador UUIDv7 gerado no DuckDB
  eventRunId <- DuckdbGetQueryTemplate("duckdb_select_UUIDV7.sql")$ID

  # Grava o run ID no armazenamento da configuracao
  ConfigSet(
    configKey   = "event_run_id",
    configValue = eventRunId
  )

  # Informa o mes e a execucao
  cli_inform("IngestCurrent do mês {ConfigGet('data_referencia_edit')}; execução {eventRunId}.")

  ## Processamento do pipeline de cada ingestao de tabela
  ingestionResults <- map(
    .x = split(ingestionTableList, seq_row(ingestionTableList)),
    .f = RunPipeline
  ) |>
    bind_rows()

  # Adiciona id do processamento completo
  ingestionResults$EVENT_RUN_ID <- eventRunId

  ## Mantem os ZIPs na entrada quando alguma tabela falhou

  # Quantidade de tabelas com falha
  failCount <- sum(ingestionResults$LOAD_STATUS == "FAIL")

  # Interrompe sem transferir os ZIPs para o backup
  if(failCount > 0L){
    cli_abort(
      "Ingestão com {failCount} falha{?s}; os ZIPs permanecem na entrada.",
      call = caller_env()
    )
  }

  # Transfere zip em backup
  ArchiveCurrentSourceZips(zipFilesTable)

  # Retorna resultdos do pipeline
  return(ingestionResults)
}
####
## Fim
#
