# Serving: Loading (COPY_LOAD, INSERT_TABLE) e Reconciling (RECONCILE_TABLE,
# SEAL_TABLE), um ramo por tabela. Todos os passos dependem tambem do extract_txt e
# do read_layout (afterStep)
BuildPipelineServing <- function(tableValues){
  tarchetypes::tar_map(
    values = BindTargetSymbols(tableValues, c("table_info", "extract_txt", "read_layout", "read_constraints", "conform_table")),
    names = "table_code",
    tarchetypes::tar_plan(
      # Loading
      copy_load = RunStep(
        "COPY_LOAD", start_run, table_info,
        CopyLoad(table_info, read_constraints, conform_table),
        afterStep = list(extract_txt, read_layout)
      ),
      insert_table = RunStep(
        "INSERT_TABLE", start_run, table_info,
        InsertTable(start_run, table_info, read_constraints, copy_load),
        afterStep = list(extract_txt, read_layout)
      ),
      # Reconciling
      reconcile_table = RunStep(
        "RECONCILE_TABLE", start_run, table_info,
        ReconcileTable(table_info, read_constraints, insert_table),
        afterStep = list(extract_txt, read_layout)
      ),
      seal_table = RunStep(
        "SEAL_TABLE", start_run, table_info,
        SealTable(start_run, table_info, reconcile_table),
        afterStep = list(extract_txt, read_layout)
      )
    )
  )
}
####
## Fim
#
