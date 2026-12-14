DropWorkTables <- function(concludedManifest){

  ## Remove a pasta dos TXT extraidos do ZIP
  LoggerPipelineBlock("Remove a pasta dos TXT extraidos do ZIP")

  # Pasta dos arquivos extraidos no store do pipeline
  pathExtract <- file.path(tar_path_store(), "extracted_txt")

  # Remove a pasta e os dois TXT
  unlink(
    x = pathExtract,
    recursive = TRUE
  )

  # Pasta ainda presente depois da remocao
  isExtractLeft <- dir.exists(pathExtract)

  # Interrompe quando a pasta dos TXT extraidos nao foi removida
  if(isExtractLeft){
    cli_abort("Pasta dos TXT extraídos não removida: {.path {pathExtract}}.")
  }

  ## Remove o schema de trabalho do motor de processamento, com todas as suas tabelas
  LoggerPipelineBlock(
    "Remove o schema de trabalho do motor de processamento, com todas as suas tabelas"
  )
  DuckdbExecuteTemplate(fileTemplate = "duckdb_drop_SCHEMA_INGESTION.sql")

  ## Remove a _STAGE da tabela no Oracle
  LoggerPipelineBlock("Remove a _STAGE da tabela no Oracle")
  DuckdbOracleExecuteTemplate(
    fileTemplate = "oracle_drop_TABLE_STAGE.sql",
    tagsTemplate = list(
      tag_table_name = concludedManifest$TABLE_NAME
    )
  )

  # Retorna a entrega concluida
  return(concludedManifest)
}
####
## Fim
#
