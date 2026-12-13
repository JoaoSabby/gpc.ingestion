CleanseStage <- function(sourceBatch, rawBatch, sourceDataLayout){

  ## Monta a expressao de limpeza de cada coluna

  # Colunas do arquivo de dados, na ordem do layout
  columnNames <- sourceDataLayout$COLUMN_NAME

  # Texto sem caracteres de controle e sem espacos nas pontas
  cleanText <- glue("trim(regexp_replace(\"{columnNames}\", '[[:cntrl:]]', '', 'g'))")

  # Texto vazio vira NULL; CASE em vez de NULLIF porque o quack nao envia NULLIF ao servidor
  cleanExpressions <- glue(
    "CASE WHEN {cleanText} = '' THEN NULL ELSE {cleanText} END AS \"{columnNames}\""
  )

  ## Grava a tabela higienizada
  DuckdbExecuteTemplate(
    fileTemplate = "duckdb_create_TABLE_CLEAN.sql",
    tagsTemplate = list(
      tag_table_name         = sourceBatch$TABLE_NAME,
      tag_column_expressions = str_flatten(cleanExpressions, collapse = ",\n  ")
    )
  )

  ## Monta o stage higienizado, com as linhas lidas no lote bruto
  cleanStage <- tibble(
    TABLE_NAME      = sourceBatch$TABLE_NAME,
    STAGE_TABLE     = paste0(sourceBatch$TABLE_NAME, "_CLEAN"),
    TOTAL_ROW_COUNT = rawBatch$TOTAL_ROW_COUNT
  )

  # Retorna o stage higienizado
  return(cleanStage)
}
####
## Fim
#
