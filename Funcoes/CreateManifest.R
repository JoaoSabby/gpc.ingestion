CreateManifest <- function(workSchema, sourceDataFile){

  ## Monta a chave da entrega

  # Identificador da execucao
  ingestRunId <- ConfigGet("ingest_run_id")

  # Identificador UUIDv7 do manifesto gerado no DuckDB
  manifestId <- DuckdbGetQueryTemplate("duckdb_select_UUIDV7.sql")$ID

  ## Localiza, no MERGE, a ultima entrega concluida da tabela

  # Ultimo manifesto concluido; vazio no APPEND ou sem entrega anterior
  lastManifest <- tibble(
    ID_DI_INGEST_MANIFEST = character(0L),
    FILE_SHA256 = character(0L),
    ID_DI_INGEST_MANIFEST_ORIGINAL = character(0L)
  )

  # No MERGE, le o ultimo manifesto concluido pelo UUIDv7, ordenado no tempo
  if(identical(workSchema$LOAD_MODE, "MERGE")){
    lastManifest <- Db("DI_INGEST_MANIFEST", exibirTabela = FALSE) |>
      filter(
        TABLE_CODE == !!workSchema$TABLE_CODE,
        INGEST_PHASE == "CONCLUDED"
      ) |>
      arrange(desc(ID_DI_INGEST_MANIFEST)) |>
      head(1L) |>
      select(ID_DI_INGEST_MANIFEST, FILE_SHA256, ID_DI_INGEST_MANIFEST_ORIGINAL) |>
      collect()
  }

  ## Define a fase inicial: arquivo igual ao da ultima entrega conclui sem carga

  # Tabela com entrega concluida anterior no MERGE
  hasLastManifest <- (nrow(lastManifest) == 1L)

  # Arquivo de dados igual ao da ultima entrega concluida da tabela
  isSameFile <- hasLastManifest && identical(lastManifest$FILE_SHA256, sourceDataFile$FILE_SHA256)

  # Fase padrao: arquivo extraido, sem entrega de origem
  ingestPhase <- "EXTRACTED"

  # Manifesto que carregou o arquivo, no SQL; nulo quando a entrega segue a carga
  originalManifestSql <- "NULL"

  # Arquivo igual: conclui apontando o manifesto que carregou o arquivo, que e o de origem
  # da ultima entrega quando ela tambem foi concluida sem carga
  if(isSameFile){
    ingestPhase <- "CONCLUDED"
    originalManifestSql <- paste0(
      "'",
      fcoalesce(lastManifest$ID_DI_INGEST_MANIFEST_ORIGINAL, lastManifest$ID_DI_INGEST_MANIFEST),
      "'"
    )
  }

  ## Registra a entrega da tabela no mes, sem contagens
  DuckdbOracleExecuteTemplate(
    fileTemplate = "oracle_insert_DI_INGEST_MANIFEST.sql",
    tagsTemplate = list(
      tag_ingest_run_id = ingestRunId,
      tag_manifest_id = manifestId,
      tag_table_code = workSchema$TABLE_CODE,
      tag_data_referencia = workSchema$DATA_REFERENCIA,
      tag_ingest_phase = ingestPhase,
      tag_source_zip = stri_replace_all_fixed(workSchema$SOURCE_ZIP, "'", "''"),
      tag_zip_sha256 = workSchema$ZIP_SHA256,
      tag_source_file = stri_replace_all_fixed(sourceDataFile$SOURCE_FILE, "'", "''"),
      tag_file_sha256 = sourceDataFile$FILE_SHA256,
      tag_file_size_bytes = sourceDataFile$FILE_SIZE_BYTES,
      tag_manifest_original = originalManifestSql
    )
  )

  ## Registra o manifesto no log do pipeline
  log_info(
    ID_DI_INGEST_MANIFEST = manifestId,
    INGEST_PHASE = ingestPhase,
    FILE_SHA256 = sourceDataFile$FILE_SHA256
  )

  ## Arquivo igual: apaga o que o processo criou ate aqui e cancela o no; os nos seguintes,
  ## inclusive a DropWorkTables, nao rodam, e ReadIngestionResult conclui a tabela pelo
  ## manifesto

  # Apaga a pasta dos TXT extraidos e o schema de trabalho quando o arquivo e igual; o
  # layout so e extraido depois do manifesto, entao a pasta tem apenas o TXT de dados
  if(isSameFile){
    unlink(
      x = file.path(tar_path_store(), "extracted_txt"),
      recursive = TRUE
    )
    DuckdbExecuteTemplate(fileTemplate = "duckdb_drop_SCHEMA_INGESTION.sql")
  }

  # Cancela o no quando o arquivo e igual
  tar_cancel(isSameFile)

  ## Monta o manifesto da entrega: chave da carga, tabela, modo de carga, ZIP e layout a
  ## extrair e chave do manifesto
  ingestManifest <- tibble(
    TABLE_CODE = workSchema$TABLE_CODE,
    DATA_REFERENCIA = workSchema$DATA_REFERENCIA,
    TABLE_NAME = workSchema$TABLE_NAME,
    LOAD_MODE = workSchema$LOAD_MODE,
    SOURCE_ZIP = workSchema$SOURCE_ZIP,
    LAYOUT_ENTRY = workSchema$LAYOUT_ENTRY,
    ID_DI_INGEST_RUN = ingestRunId,
    ID_DI_INGEST_MANIFEST = manifestId
  )

  # Retorna o manifesto da entrega
  return(ingestManifest)
}
####
## Fim
#
