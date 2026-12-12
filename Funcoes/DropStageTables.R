DropStageTables <- function(profileColumn){

  ## Remove as tabelas de trabalho da tabela no motor de processamento
  DuckdbExecuteTemplate(
    fileTemplate = "duckdb_drop_TABLE_WORK.sql",
    tagsTemplate = list(tag_table_name = profileColumn$TABLE_NAME)
  )

  ## Remove os arquivos extraidos do ZIP
  unlink(file.path(tar_path_store(), "extract"), recursive = TRUE)

  # Retorna o perfil gravado, que marca a tabela como concluida
  return(profileColumn)
}
####
## Fim
#
