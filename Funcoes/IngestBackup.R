IngestBackup <- function(tableName, dataReferencia = NULL, eventReason = "HISTORY_LOAD",
                         reasonText = NULL){

  ## Valida os argumentos

  # Motivos aceitos pela DI_LOAD_EVENT
  eventReasons <- c(
    "NEW_MONTH",
    "HISTORY_LOAD",
    "SOURCE_CORRECTED",
    "LOAD_DEFECT",
    "LAYOUT_CHANGED",
    "AUDIT_REQUEST"
  )

  # Tabela informada como texto preenchido
  isTableName <- is_string(tableName) && nzchar(tableName)

  # Interrompe quando a tabela nao e um texto
  if(!isTableName){
    cli_abort("{.arg tableName} deve ser o nome de uma tabela.", call = caller_env())
  }

  # Motivo informado entre os aceitos
  isKnownReason <- is_string(eventReason) && eventReason %in% eventReasons

  # Interrompe quando o motivo nao esta entre os aceitos
  if(!isKnownReason){
    cli_abort("{.arg eventReason} deve ser um de {.val {eventReasons}}.", call = caller_env())
  }

  # Motivo de rotina: carga de mes novo ou do historico
  isRoutine <- eventReason %in% c("NEW_MONTH", "HISTORY_LOAD")

  # Justificativa informada como texto nao vazio
  hasReasonText <- is_string(reasonText) && nzchar(str_trim(reasonText))

  # Interrompe quando o motivo fora da rotina vem sem justificativa
  if(!isRoutine && !hasReasonText){
    cli_abort(
      "{.arg reasonText} é obrigatório para o motivo {.val {eventReason}}.",
      call = caller_env()
    )
  }

  ## Limpa o armazenamento da configuracao
  ConfigReset()

  ## Grava as configuracoes iniciais do projeto
  ConfigPipeline()

  ## Grava origem, motivo e justificativa dos eventos da task

  # Origem dos ZIPs
  ConfigSet(
    configKey   = "source_kind",
    configValue = "BACKUP"
  )

  # Motivo do evento
  ConfigSet(
    configKey   = "event_reason",
    configValue = eventReason
  )

  # Justificativa; NULL nao grava a chave
  ConfigSet(
    configKey   = "reason_text",
    configValue = reasonText
  )

  ## Meses do backup da tabela, em ordem
  ingestionTableList <- ComposeBackupTableList(
    tableName = tableName,
    dataReferencia = dataReferencia
  ) |>
    mutate(
      STORE_PIPELINE = file.path(
        ConfigGet("path_store"),
        TABLE_CODE,
        str_remove_all(as.character(DATA_REFERENCIA), "-")
      )
    )

  # Arquivo de bloqueio
  lockPath <- CreateIngestionLock(
    lockDescription = paste("IngestBackup", tableName),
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
  monthCount <- nrow(ingestionTableList)
  cli_inform("IngestBackup de {tableName}: {monthCount} m{?ês/eses}; execução {eventRunId}.")

  ## Painel de acompanhamento, encerrado ao fim da task
  monitorProcess <- StartPipelineMonitor(
    monitorUnits = tibble(
      UNIT_LABEL = ingestionTableList$TABLE_CODE,
      UNIT_DETAIL = as.character(ingestionTableList$DATA_REFERENCIA),
      STORE_PIPELINE = ingestionTableList$STORE_PIPELINE
    ),
    monitorTitle = "Monitor de acompanhamento da recarga do backup",
    unitTitle = "Meses",
    visualHost = ConfigGet("visual_host"),
    visualPort = ConfigGet("visual_port")
  )

  # Adiciona na lista de encerramentos
  on.exit(StopPipelineMonitor(monitorProcess), add = TRUE)

  ## Processamento do pipeline de cada mes, na ordem, porque a troca de particao e da mesma
  ## tabela; a falha de um mes interrompe os seguintes
  ingestionResults <- reduce(
    .x = split(ingestionTableList, seq_row(ingestionTableList)),
    .f = function(previousResults, ingestionTable){

      # Mes anterior com falha: os seguintes nao sao processados
      if(any(previousResults$LOAD_STATUS == "FAIL")){
        return(previousResults)
      }

      # Processa o mes e acrescenta o resultado
      ingestionResult <- RunPipeline(ingestionTable)

      # Acumula os resultados ate o mes atual
      monthResults <- bind_rows(previousResults, ingestionResult)

      # Retorna os resultados ate o mes atual
      return(monthResults)
    },
    .init = tibble(LOAD_STATUS = character(0))
  )

  # Adiciona id do processamento completo
  ingestionResults$EVENT_RUN_ID <- eventRunId

  ## Dashboard com todo o historico, gerado tambem quando ha falha
  CreateIngestionDashboard(
    ingestionResults = ingestionResults
  )

  ## Relatorio final
  ShowIngestionReport(
    ingestionResults = ingestionResults
  )

  # Retorna resultados do pipeline
  return(ingestionResults)
}
####
## Fim
#
