Publish_DI_INGEST_MANIFEST <- function(sourceZip, sourceZipHash, sourceDataFile, rawTable,
  reconciledTable, tableStats){

  ## Monta a chave da entrega

  # Identificador da execucao
  ingestRunId <- ConfigGet("ingest_run_id")

  # Identificador UUIDv7 do manifesto gerado no DuckDB
  manifestId <- DuckdbGetQueryTemplate("duckdb_select_UUIDV7.sql")$ID

  ## Registra a entrega da tabela no mes, com a particao ja selada e com estatisticas
  # R2 e R3 garantem validas = carregadas e rejeitadas = lidas - carregadas
  DuckdbOracleExecute(
    TemplateRender(
      fileTemplate = "oracle_insert_DI_INGEST_MANIFEST.sql",
      tagsTemplate = list(
        tag_ingest_run_id = ingestRunId,
        tag_manifest_id = manifestId,
        tag_table_code = tableStats$TABLE_CODE,
        tag_data_referencia = tableStats$DATA_REFERENCIA,
        tag_source_zip = stri_replace_all_fixed(sourceZip$SOURCE_ZIP, "'", "''"),
        tag_zip_sha256 = sourceZipHash$ZIP_SHA256,
        tag_source_file = stri_replace_all_fixed(sourceDataFile$SOURCE_FILE, "'", "''"),
        tag_file_sha256 = sourceDataFile$FILE_SHA256,
        tag_file_size_bytes = sourceDataFile$FILE_SIZE_BYTES,
        tag_total_row_count = rawTable$TOTAL_ROW_COUNT,
        tag_valid_row_count = reconciledTable$LOADED_ROW_COUNT,
        tag_rejected_row_count = rawTable$TOTAL_ROW_COUNT - reconciledTable$LOADED_ROW_COUNT,
        tag_loaded_row_count = reconciledTable$LOADED_ROW_COUNT
      )
    )
  )

  ## Monta o manifesto gravado: chave da carga, tabela e chave do manifesto
  ingestManifest <- tibble(
    TABLE_CODE = tableStats$TABLE_CODE,
    DATA_REFERENCIA = tableStats$DATA_REFERENCIA,
    TABLE_NAME = tableStats$TABLE_NAME,
    ID_DI_INGEST_RUN = ingestRunId,
    ID_DI_INGEST_MANIFEST = manifestId
  )

  # Retorna o manifesto gravado
  return(ingestManifest)
}
####
## Fim
#
