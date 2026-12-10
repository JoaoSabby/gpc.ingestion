Publish_DI_LOAD_MANIFEST <- function(sealedTable, reconciledCounts, ingestionContext){

  ## Registra o manifesto do evento uma unica vez
  eventTags <- list(tag_event_id = ingestionContext$ID_DI_LOAD_EVENT)
  DuckdbOracleExecute(TemplateRender(
    fileTemplate = "oracle_insert_DI_LOAD_MANIFEST.sql",
    tagsTemplate = c(eventTags, list(
      tag_manifest_id = GenerateUUIDv7(),
      tag_table_code = ingestionContext$TABLE_CODE,
      tag_data_reference_date = format(ingestionContext$DATA_REFERENCIA),
      tag_load_mode = ingestionContext$LOAD_MODE,
      tag_source_zip = gsub("'", "''", ingestionContext$SOURCE_ZIP, fixed = TRUE),
      tag_source_file = gsub("'", "''", reconciledCounts$SOURCE_FILE, fixed = TRUE),
      tag_file_sha256 = reconciledCounts$FILE_SHA256,
      tag_file_size_bytes = format(reconciledCounts$FILE_SIZE_BYTES, scientific = FALSE),
      tag_file_encoding = reconciledCounts$FILE_ENCODING,
      tag_total_row_count = format(reconciledCounts$TOTAL_ROW_COUNT, scientific = FALSE),
      tag_valid_row_count = format(reconciledCounts$VALID_ROW_COUNT, scientific = FALSE),
      tag_rejected_row_count = format(reconciledCounts$REJECTED_ROW_COUNT, scientific = FALSE),
      tag_loaded_row_count = format(reconciledCounts$LOADED_ROW_COUNT, scientific = FALSE),
      tag_partition_name = sealedTable$PARTITION_NAME
    ))
  ))

  ## Manifesto gravado, novo ou de uma execucao anterior do mesmo evento
  loadManifest <- DuckdbOracleQuery(TemplateRender(
    fileTemplate = "oracle_select_DI_LOAD_MANIFEST_EVENT.sql", tagsTemplate = eventTags
  ))
  if(nrow(loadManifest) != 1L){
    cli_abort("Manifesto do evento {.val {ingestionContext$ID_DI_LOAD_EVENT}} nao gravado.")
  }

  list(
    ID_DI_LOAD_MANIFEST = loadManifest$ID_DI_LOAD_MANIFEST,
    ID_DI_LOAD_EVENT = ingestionContext$ID_DI_LOAD_EVENT,
    LOADED_ROW_COUNT = as.numeric(loadManifest$LOADED_ROW_COUNT)
  )
}
####
## Fim
#
