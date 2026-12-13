CleanseTable <- function(rawTable){

  ## Grava a tabela higienizada a partir da tabela bruta
  DuckdbExecuteTemplate(
    fileTemplate = "duckdb_create_TABLE_CLEAN.sql",
    tagsTemplate = list(
      tag_table_name = rawTable$TABLE_NAME
    )
  )

  ## Monta a tabela higienizada

  # Nome da tabela higienizada no catalogo qk
  cleanTableName <- paste0(rawTable$TABLE_NAME, "_CLEAN")

  # Chave da carga, tabela de destino e tabela higienizada
  cleanTable <- tibble(
    TABLE_CODE = rawTable$TABLE_CODE,
    DATA_REFERENCIA = rawTable$DATA_REFERENCIA,
    TABLE_NAME = rawTable$TABLE_NAME,
    CLEAN_TABLE = cleanTableName
  )

  # Retorna a tabela higienizada
  return(cleanTable)
}
####
## Fim
#
