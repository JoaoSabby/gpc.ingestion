Publish_DI_LOAD_MANIFEST <- function(sealedTable, reconciledCounts, ingestionContext){

  ## Registra o manifesto do evento uma unica vez

  # Texto com aspas simples dobradas, para uso em literal SQL
  sourceZip <- str_replace_all(ingestionContext$SOURCE_ZIP, fixed("'"), "''")
  sourceFile <- str_replace_all(reconciledCounts$SOURCE_FILE, fixed("'"), "''")

  # Identificador UUIDv7 do manifesto gerado no DuckDB
  manifestId <- DuckdbGetQueryTemplate("duckdb_select_UUIDV7.sql")$ID

  # Grava o manifesto; o insert ignora o evento que ja tem manifesto
  DuckdbOracleExecute(
    TemplateRender(
      fileTemplate = "oracle_insert_DI_LOAD_MANIFEST.sql",
      tagsTemplate = list(
        tag_event_id = ingestionContext$ID_DI_LOAD_EVENT,
        tag_manifest_id = manifestId,
        tag_table_code = ingestionContext$TABLE_CODE,
        tag_data_reference_date = as.character(as.Date(ingestionContext$DATA_REFERENCIA)),
        tag_load_mode = ingestionContext$LOAD_MODE,
        tag_source_zip = sourceZip,
        tag_source_file = sourceFile,
        tag_file_sha256 = reconciledCounts$FILE_SHA256,
        tag_file_size_bytes = as.character(reconciledCounts$FILE_SIZE_BYTES),
        tag_file_encoding = reconciledCounts$FILE_ENCODING,
        tag_total_row_count = as.character(reconciledCounts$TOTAL_ROW_COUNT),
        tag_valid_row_count = as.character(reconciledCounts$VALID_ROW_COUNT),
        tag_rejected_row_count = as.character(reconciledCounts$REJECTED_ROW_COUNT),
        tag_loaded_row_count = as.character(reconciledCounts$LOADED_ROW_COUNT),
        tag_partition_name = sealedTable$PARTITION_NAME
      )
    )
  )

  ## Confere o manifesto gravado, novo ou de uma execucao anterior do mesmo evento

  # Manifesto do evento
  eventManifest <- Db("DI_LOAD_MANIFEST", exibirTabela = FALSE) |>
    filter(ID_DI_LOAD_EVENT == !!ingestionContext$ID_DI_LOAD_EVENT) |>
    select(ID_DI_LOAD_MANIFEST, LOADED_ROW_COUNT) |>
    collect()

  # Interrompe quando o evento nao tem exatamente um manifesto
  if(nrow(eventManifest) != 1L){
    cli_abort("Manifesto do evento {.val {ingestionContext$ID_DI_LOAD_EVENT}} nao gravado.")
  }

  ## Descreve o manifesto do evento
  loadManifest <- list(
    ID_DI_LOAD_MANIFEST = eventManifest$ID_DI_LOAD_MANIFEST,
    ID_DI_LOAD_EVENT = ingestionContext$ID_DI_LOAD_EVENT,
    LOADED_ROW_COUNT = as.numeric(eventManifest$LOADED_ROW_COUNT)
  )

  # Retorna o manifesto do evento
  return(loadManifest)
}
####
## Fim
#
