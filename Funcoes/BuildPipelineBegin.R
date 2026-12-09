# Orchestration: abertura da execucao do mes informado pelo _Main.R (START_RUN)
BuildPipelineBegin <- function(){

  # Mes de referencia informado pelo _Main.R
  dataReferencia <- as.Date(Sys.getenv("INGESTION_DATA_REFERENCIA"))
  if(is.na(dataReferencia)){
    cli::cli_abort("Execute o pipeline pelo {.file _Main.R}, que informa o mês de referência.")
  }

  tarchetypes::tar_plan(
    targets::tar_target_raw("start_run", rlang::expr(StartRun(!!dataReferencia)))
  )
}
####
## Fim
#
