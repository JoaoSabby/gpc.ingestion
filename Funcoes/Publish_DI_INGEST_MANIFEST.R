Publish_DI_INGEST_MANIFEST <- function(sealedTable, reconciledCounts){

  ## Le a tabela do mes gravada pela IngestCurrent
  ingestionTable <- ConfigGet("ingestion_table")

  ## Monta os dados da entrega

  # Identificador da execucao
  ingestRunId <- ConfigGet("ingest_run_id")

  # Identificador UUIDv7 do manifesto gerado no DuckDB
  manifestId <- DuckdbGetQueryTemplate("duckdb_select_UUIDV7.sql")$ID

  # Caminho do ZIP com aspas simples dobradas, para o literal SQL
  sourceZip <- str_replace_all(reconciledCounts$SOURCE_ZIP, fixed("'"), "''")

  # Nome do arquivo com aspas simples dobradas, para o literal SQL
  sourceFile <- str_replace_all(reconciledCounts$SOURCE_FILE, fixed("'"), "''")

  ## Registra a entrega da tabela no mes
  DuckdbOracleExecute(
    TemplateRender(
      fileTemplate = "oracle_insert_DI_INGEST_MANIFEST.sql",
      tagsTemplate = list(
        tag_ingest_run_id      = ingestRunId,
        tag_manifest_id        = manifestId,
        tag_table_code         = ingestionTable$TABLE_CODE,
        tag_data_referencia    = as.character(as_date(ingestionTable$DATA_REFERENCIA)),
        tag_source_zip         = sourceZip,
        tag_zip_sha256         = reconciledCounts$ZIP_SHA256,
        tag_source_file        = sourceFile,
        tag_file_sha256        = reconciledCounts$FILE_SHA256,
        tag_file_size_bytes    = as.character(reconciledCounts$FILE_SIZE_BYTES),
        tag_total_row_count    = as.character(reconciledCounts$TOTAL_ROW_COUNT),
        tag_valid_row_count    = as.character(reconciledCounts$VALID_ROW_COUNT),
        tag_rejected_row_count = as.character(reconciledCounts$REJECTED_ROW_COUNT),
        tag_loaded_row_count   = as.character(reconciledCounts$LOADED_ROW_COUNT)
      )
    )
  )

  ## Descreve o manifesto gravado
  ingestManifest <- list(
    ID_DI_INGEST_RUN      = ingestRunId,
    ID_DI_INGEST_MANIFEST = manifestId,
    TABLE_NAME            = sealedTable$TABLE_NAME
  )

  # Retorna a chave do manifesto
  return(ingestManifest)
}
####
## Fim
#
