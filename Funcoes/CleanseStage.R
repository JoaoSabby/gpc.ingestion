CleanseStage <- function(stageTable, sourceLayout){

  ## Remove controles, apara espacos e transforma texto vazio em NULL; usa CASE em vez de
  ## NULLIF porque o quack nao envia NULLIF ao servidor e recusa o CTAS entre tabelas do qk
  cleanExpressions <- sprintf(
    paste0(
      "CASE WHEN trim(regexp_replace(\"%1$s\", '[[:cntrl:]]', '', 'g')) = '' THEN NULL ",
      "ELSE trim(regexp_replace(\"%1$s\", '[[:cntrl:]]', '', 'g')) END AS \"%1$s\""
    ),
    sourceLayout
  )

  ## Grava a tabela higienizada
  DuckdbExecute(TemplateRender(
    fileTemplate = "duckdb_create_TABLE_CLEAN.sql",
    tagsTemplate = list(
      tag_table_name = stageTable$TABLE_NAME,
      tag_column_expressions = paste(cleanExpressions, collapse = ",\n  ")
    )
  ))

  ## Mesmo stage, agora apontando para a tabela higienizada
  stageTable$STAGE_TABLE <- sprintf("%s_CLEAN", stageTable$TABLE_NAME)
  stageTable$SOURCE_LAYOUT <- sourceLayout
  stageTable
}
####
## Fim
#
