DropStageTables <- function(loadEvent, pipelineConfig){

  ## Remove as tabelas de trabalho da tabela no motor de processamento
  DuckdbExecute(TemplateRender(
    fileTemplate = "duckdb_drop_TABLE_WORK.sql",
    tagsTemplate = list(tag_table_name = loadEvent$TABLE_NAME)
  ))

  ## Remove os arquivos extraidos do ZIP; o store do evento permanece
  unlink(
    file.path(
      pipelineConfig$path_store, loadEvent$TABLE_CODE, format(loadEvent$DATA_REFERENCIA, "%Y%m"),
      loadEvent$ID_DI_LOAD_EVENT, "extract"
    ),
    recursive = TRUE
  )

  invisible(loadEvent$TABLE_NAME)
}
####
## Fim
#
