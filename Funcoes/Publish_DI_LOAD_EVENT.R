Publish_DI_LOAD_EVENT <- function(loadEvent){

  ## Texto livre como literal SQL ou NULL
  reasonText <- if(is.na(loadEvent$REASON_TEXT)){
    "NULL"
  } else {
    sprintf("'%s'", gsub("'", "''", substr(loadEvent$REASON_TEXT, 1L, 4000L), fixed = TRUE))
  }

  ## Registra o evento uma unica vez
  DuckdbOracleExecute(TemplateRender(
    fileTemplate = "oracle_insert_DI_LOAD_EVENT.sql",
    tagsTemplate = list(
      tag_event_id = loadEvent$ID_DI_LOAD_EVENT,
      tag_task_run_id = loadEvent$TASK_RUN_ID,
      tag_table_code = loadEvent$TABLE_CODE,
      tag_data_reference_date = format(loadEvent$DATA_REFERENCIA),
      tag_load_mode = loadEvent$LOAD_MODE,
      tag_source_kind = loadEvent$SOURCE_KIND,
      tag_source_zip = gsub("'", "''", loadEvent$SOURCE_ZIP, fixed = TRUE),
      tag_event_reason = loadEvent$EVENT_REASON,
      tag_reason_text = reasonText,
      tag_requested_by = Sys.info()[["user"]],
      tag_host_name = Sys.info()[["nodename"]]
    )
  ))

  loadEvent
}
####
## Fim
#
