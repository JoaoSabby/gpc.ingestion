# Transformation: Cleansing (CLEANSE_STAGE, READ_CONSTRAINTS) e Conforming
# (VALIDATE_STAGE, CONFORM_TABLE), um ramo por tabela. Os passos dependem tambem do
# extract_txt (afterStep): um ZIP ou TXT novo invalida toda a cadeia da tabela
BuildPipelineTransformation <- function(tableValues){
  tarchetypes::tar_map(
    values = BindTargetSymbols(tableValues, c("table_info", "extract_txt", "read_layout", "stage_txt")),
    names = "table_code",
    tarchetypes::tar_plan(
      # Cleansing
      cleanse_stage = RunStep(
        "CLEANSE_STAGE", start_run, table_info,
        CleanseStage(table_info, read_layout, stage_txt),
        afterStep = extract_txt
      ),
      read_constraints = RunStep(
        "READ_CONSTRAINTS", start_run, table_info, ReadConstraints(table_info),
        afterStep = list(cleanse_stage, extract_txt)
      ),
      # Conforming
      validate_stage = RunStep(
        "VALIDATE_STAGE", start_run, table_info,
        ValidateStage(start_run, table_info, read_layout, read_constraints, cleanse_stage),
        afterStep = extract_txt
      ),
      # Um layout novo muda a leitura: dependencia tambem do read_layout
      conform_table = RunStep(
        "CONFORM_TABLE", start_run, table_info,
        ConformTable(table_info, read_constraints, validate_stage),
        afterStep = list(extract_txt, read_layout)
      )
    )
  )
}
####
## Fim
#
