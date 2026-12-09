# Ingestion: Extracting (EXTRACT_TXT, EXTRACT_LAYOUT) e Staging (READ_LAYOUT,
# STAGE_TXT), um ramo por tabela. As tabelas de trabalho ficam fora do targets; por
# isso a extracao depende do ZIP de entrada (input_zip, format = "file")
BuildPipelineIngestion <- function(tableValues){
  tarchetypes::tar_map(
    values = tableValues,
    names = "table_code",
    tarchetypes::tar_plan(
      table_info = list(TABLE_CODE = table_code, TABLE_NAME = table_name, BATCH_NUM = batch_num, LOAD_MODE = load_mode),
      # Extracting
      targets::tar_target(
        input_zip,
        file.path(GetPaths()$input, NameZipFile(table_info$BATCH_NUM, start_run$data_referencia)),
        format = "file"
      ),
      targets::tar_target(
        extract_txt,
        RunStep("EXTRACT_TXT", start_run, table_info, ExtractTxt(start_run, table_info), afterStep = input_zip),
        format = "file"
      ),
      targets::tar_target(
        extract_layout,
        RunStep(
          "EXTRACT_LAYOUT", start_run, table_info, ExtractLayout(start_run, table_info),
          afterStep = list(extract_txt, input_zip)
        ),
        format = "file"
      ),
      # Staging
      read_layout = RunStep("READ_LAYOUT", start_run, table_info, ReadLayout(extract_layout)),
      stage_txt = RunStep("STAGE_TXT", start_run, table_info, StageTxt(table_info, extract_txt, read_layout))
    )
  )
}
####
## Fim
#
