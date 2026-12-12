Publish_DI_LOAD_EVENT <- function(){

  ## Le o evento gravado pela task
  loadEvent <- ConfigGet("load_event")

  # Interrompe quando a task nao gravou um evento
  if(!is.data.frame(loadEvent) || nrow(loadEvent) != 1L){
    cli_abort("Nenhum evento gravado em {.val load_event} pela task.", call = caller_env())
  }

  ## Monta os literais de texto livre

  # Justificativa limitada ao tamanho da coluna, com aspas simples escapadas
  reasonText <- loadEvent$REASON_TEXT |>
    str_sub(start = 1L, end = 4000L) |>
    str_replace_all(pattern = fixed("'"), replacement = "''")

  # Sem justificativa, a coluna recebe NULL
  reasonLiteral <- "NULL"

  # Com justificativa, a coluna recebe o texto entre aspas
  if(!is.na(reasonText)){
    reasonLiteral <- paste0("'", reasonText, "'")
  }

  # Caminho do ZIP com aspas simples escapadas
  sourceZip <- str_replace_all(
    string      = loadEvent$SOURCE_ZIP,
    pattern     = fixed("'"),
    replacement = "''"
  )

  ## Registra o evento uma unica vez; o evento retomado ja existe e nao e repetido
  DuckdbOracleExecute(TemplateRender(
    fileTemplate = "oracle_insert_DI_LOAD_EVENT.sql",
    tagsTemplate = list(
      tag_event_id            = loadEvent$ID_DI_LOAD_EVENT,
      tag_task_run_id         = loadEvent$TASK_RUN_ID,
      tag_table_code          = loadEvent$TABLE_CODE,
      tag_data_reference_date = as.character(as.Date(loadEvent$DATA_REFERENCIA)),
      tag_load_mode           = loadEvent$LOAD_MODE,
      tag_source_kind         = loadEvent$SOURCE_KIND,
      tag_source_zip          = sourceZip,
      tag_event_reason        = loadEvent$EVENT_REASON,
      tag_reason_text         = reasonLiteral,
      tag_requested_by        = Sys.info()[["user"]],
      tag_host_name           = Sys.info()[["nodename"]]
    )
  ))

  ## Monta o contexto do pipeline

  # Campos do evento registrado
  ingestionContext <- as.list(loadEvent)

  # Pasta de extracao do ZIP, propria do evento
  ingestionContext$PATH_EXTRACT <- file.path(
    ConfigGet("path_store"),
    "extract",
    loadEvent$TABLE_CODE,
    loadEvent$ID_DI_LOAD_EVENT
  )

  # Retorna o contexto do pipeline: o evento da tabela no mes
  return(ingestionContext)
}
####
## Fim
#
