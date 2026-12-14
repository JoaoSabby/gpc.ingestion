IngestCurrent <- function(){

  ## Trava a ingestao antes de alterar a configuracao, que outra execucao pode estar usando

  # Arquivo de bloqueio, com a pasta do store lida direto do arquivo de configuracao
  lockPath <- CreateIngestionLock(
    lockDescription = "IngestCurrent",
    lockPath = file.path(ReadYamlFile("config.yaml")$path_store, "pipeline.lock")
  )
  on.exit(unlink(lockPath, recursive = TRUE), add = TRUE)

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

  ## Registro da execucao

  # Identificador UUIDv7 gerado no DuckDB
  ingestRunId <- DuckdbGetQueryTemplate("duckdb_select_UUIDV7.sql")$ID

  # Grava o identificador no armazenamento da configuracao
  ConfigSet(
    configKey   = "ingest_run_id",
    configValue = ingestRunId
  )

  # Grava o processo, que identifica a execucao no log do pipeline
  ConfigSet(
    configKey   = "ingest_process",
    configValue = "IngestCurrent"
  )

  # Registra a execucao no Oracle, antes dos pipelines das tabelas
  Publish_DI_INGEST_RUN(
    ingestRunId = ingestRunId,
    sourceKind  = "CURRENT",
    runReason   = "NEW_MONTH"
  )

  # Informa o mes e a execucao
  cli_inform("IngestCurrent do mês {ConfigGet('data_referencia_edit')}; execução {ingestRunId}.")

  ## Processamento do pipeline de cada ingestao de tabela
  ingestionResults <- map(
    .x = split(ingestionTableList, seq_row(ingestionTableList)),
    .f = RunPipeline
  ) |>
    bind_rows()

  # Adiciona o identificador da execucao
  ingestionResults$ID_DI_INGEST_RUN <- ingestRunId

  ## Mantem os ZIPs na entrada quando alguma tabela falhou

  # Quantidade de tabelas com falha
  failCount <- sum(ingestionResults$LOAD_STATUS == "FAIL")

  # Codigo e motivo de cada tabela com falha
  failDetails <- ingestionResults |>
    filter(LOAD_STATUS == "FAIL") |>
    mutate(FAIL_DETAIL = paste0(TABLE_CODE, ": ", MESSAGE)) |>
    pull(FAIL_DETAIL) |>
    str_flatten(collapse = "; ")

  # Interrompe sem transferir os ZIPs para o backup
  if(failCount > 0L){
    cli_abort(
      "Ingestão com {failCount} falha{?s}; os ZIPs permanecem na entrada. {failDetails}",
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
