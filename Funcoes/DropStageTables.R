DropStageTables <- function(loadProfile, ingestionContext){

  ## Remove as tabelas de trabalho da tabela no motor de processamento
  DuckdbExecute(
    TemplateRender(
      fileTemplate = "duckdb_drop_TABLE_WORK.sql",
      tagsTemplate = list(tag_table_name = ingestionContext$TABLE_NAME)
    )
  )

  ## Remove os arquivos extraidos do ZIP do evento concluido
  unlink(ingestionContext$PATH_EXTRACT, recursive = TRUE)

  # Retorna o perfil gravado, que marca o evento como concluido
  return(loadProfile)
}
####
## Fim
#
