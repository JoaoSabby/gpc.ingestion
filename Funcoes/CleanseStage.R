CleanseStage <- function(stageTable, sourceLayout){

  ## Monta a expressao de limpeza de cada coluna

  # Texto sem caracteres de controle e sem espacos nas pontas
  cleanText <- glue("trim(regexp_replace(\"{sourceLayout}\", '[[:cntrl:]]', '', 'g'))")

  # Texto vazio vira NULL; CASE em vez de NULLIF porque o quack nao envia NULLIF ao servidor
  cleanExpressions <- glue(
    "CASE WHEN {cleanText} = '' THEN NULL ELSE {cleanText} END AS \"{sourceLayout}\""
  )

  ## Grava a tabela higienizada
  DuckdbExecute(
    TemplateRender(
      fileTemplate = "duckdb_create_TABLE_CLEAN.sql",
      tagsTemplate = list(
        tag_table_name = stageTable$TABLE_NAME,
        tag_column_expressions = str_flatten(cleanExpressions, collapse = ",\n  ")
      )
    )
  )

  ## Aponta o stage para a tabela higienizada

  # Tabela higienizada no catalogo qk
  stageTable$STAGE_TABLE <- paste0(stageTable$TABLE_NAME, "_CLEAN")

  # Layout usado nas etapas seguintes
  stageTable$SOURCE_LAYOUT <- sourceLayout

  # Retorna o stage higienizado
  return(stageTable)
}
####
## Fim
#
