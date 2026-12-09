# Orchestration: fechamento da execucao (FINISH_RUN), depois do SEAL_TABLE de todas
# as tabelas
BuildPipelineFinish <- function(tableValues){
  sealTargets <- rlang::syms(make.names(paste("seal_table", tableValues$table_code, sep = "_")))
  tarchetypes::tar_plan(
    targets::tar_target_raw("finish_run", rlang::expr(FinishRun(start_run, c(!!!sealTargets))))
  )
}
####
## Fim
#
