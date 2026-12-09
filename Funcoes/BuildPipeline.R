# Monta o pipeline completo: abertura, as tres fases por tabela e o fechamento.
# Cada fase e um tar_plan mapeado por tabela (tar_map); o mes vem do _Main.R.
BuildPipeline <- function(){

  # Tabelas do processo, uma linha por ramo do pipeline
  dataMapping <- DuckdbGetQuery(TemplateRead(fileTemplate = "duckdb_select_DI_LOAD_MAPPING.sql"))
  if(nrow(dataMapping) == 0L){
    cli::cli_abort("Nenhuma tabela qualificada em {.val DI_LOAD_MAPPING}.")
  }
  tableValues <- data.frame(
    table_code = dataMapping$TABLE_CODE,
    table_name = dataMapping$TABLE_NAME,
    batch_num = as.integer(dataMapping$BATCH_NUM),
    load_mode = dataMapping$LOAD_MODE
  )

  pipeline <- list(
    BuildPipelineBegin(),
    BuildPipelineIngestion(tableValues),
    BuildPipelineTransformation(tableValues),
    BuildPipelineServing(tableValues),
    BuildPipelineFinish(tableValues)
  )

  # Telemetria em todos os passos
  tarchetypes::tar_hook_outer(targets = pipeline, hook = LogNodeRun(.x))
}
####
## Fim
#
