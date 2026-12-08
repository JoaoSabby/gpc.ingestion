#' @title Pipeline da importação mensal (targets)
#'
#' @description
#' Define o pipeline `targets` da importação mensal dos dois ZIPs para o Oracle: a
#' abertura da execução, os doze passos de cada tabela e o fechamento da execução.
#'
#' @details
#' Executado por `targets::tar_make()` a partir do `_Main.R`, que informa o mês de
#' referência na variável de ambiente `INGESTION_DATA_REFERENCIA` e aponta o store do
#' mês. As funções vêm de três pastas: as funções corporativas de `gpc.gerais`
#' (`R_DIR_GERAIS`), as funções gerais novas deste repositório (`gpc.gerais/Funcoes`) e
#' as funções do ingestion (`Funcoes`).
#'
#' Estrutura:
#'
#' 1. `start_run`: abre ou reabre a execução (`START_RUN`).
#' 1. Um ramo por tabela de `DI_LOAD_MAPPING` (`tar_map()`), com `table_info`, `input_zip` (ZIP
#'     do lote, `format = "file"`) e os doze
#'     passos, em ordem: `EXTRACT_TXT`, `EXTRACT_LAYOUT`, `READ_LAYOUT`, `STAGE_TXT`,
#'     `CLEANSE_STAGE`, `READ_CONSTRAINTS`, `VALIDATE_STAGE`, `CONFORM_TABLE`,
#'     `COPY_LOAD`, `INSERT_TABLE`, `RECONCILE_TABLE` e `SEAL_TABLE`. Cada passo roda
#'     dentro de `IngestionRunStep()`, que registra início, fim ou falha no manifesto.
#' 1. `finish_run`: fecha a execução quando todos os `SEAL_TABLE` terminam
#'     (`FINISH_RUN`).
#'
#' Com `error = "trim"`, o erro de uma tabela não impede as outras; os passos que
#' dependem do que falhou não começam. Na reexecução, o `targets` pula os passos
#' concluídos e cada tabela recomeça no passo que falhou. Os passos de extração usam
#' `format = "file"`. Todo passo é envolvido por `LogNodeRun()`, que grava a telemetria.
#'
#' @references
#' Landau, W. M. (2021). The targets R package: a dynamic Make-like function-oriented
#' pipeline toolkit for reproducibility and high-performance computing. Journal of Open
#' Source Software, 6(57), 2959. \url{https://doi.org/10.21105/joss.02959}
#'
#' Plano de produção, seções 6, 7 e 11.
#'
#' @md
#'
#' @author
#' {{< include /docs/authors.qmd >}}

# Funcoes corporativas, funcoes gerais novas e funcoes do ingestion
targets::tar_source(c(
  Sys.getenv("R_DIR_GERAIS", "/soft/bdq/link/ufrgs/gpc.gerais/Funcoes"),
  "gpc.gerais/Funcoes",
  "Funcoes"
))

# Erro em uma tabela nao para as outras
targets::tar_option_set(error = "trim")

# Mes de referencia informado pelo _Main.R
dataReferencia <- as.Date(Sys.getenv("INGESTION_DATA_REFERENCIA"))
if (is.na(dataReferencia)) {
  cli::cli_abort("Execute o pipeline pelo {.file _Main.R}, que informa o mês de referência.")
}

# Tabelas do processo, uma linha por ramo do pipeline
dataMapping <- DuckdbGetQuery(TemplateRender(
  fileTemplate = "duckdb_select_DI_LOAD_MAPPING.sql.template",
  tagsTemplate = list()
))
if (nrow(dataMapping) == 0L) {
  cli::cli_abort("Nenhuma tabela qualificada em {.val DI_LOAD_MAPPING}.")
}
tableValues <- data.frame(
  table_code = dataMapping$TABLE_CODE,
  table_name = dataMapping$TABLE_NAME,
  batch_num = as.integer(dataMapping$BATCH_NUM),
  load_mode = dataMapping$LOAD_MODE
)

# Passos de cada tabela, na ordem do fluxo. As tabelas de trabalho ficam fora do
# targets; por isso a extracao depende do ZIP de entrada (input_zip, format = "file")
# e os passos depois do STAGE_TXT dependem tambem do extract_txt (afterStep): um ZIP
# ou TXT com conteudo novo invalida toda a cadeia da tabela. Do CONFORM_TABLE em
# diante, os passos dependem tambem do read_layout, pois um layout novo muda a leitura
tableTargets <- tarchetypes::tar_map(
  values = tableValues,
  names = "table_code",
  targets::tar_target(
    table_info,
    list(TABLE_CODE = table_code, TABLE_NAME = table_name, BATCH_NUM = batch_num, LOAD_MODE = load_mode)
  ),
  # Ingestion: Extracting
  targets::tar_target(
    input_zip,
    file.path(IngestionGetPaths()$input, IngestionNameZipFile(table_info$BATCH_NUM, start_run$data_referencia)),
    format = "file"
  ),
  targets::tar_target(
    extract_txt,
    IngestionRunStep("EXTRACT_TXT", start_run, table_info, IngestionExtractTxt(start_run, table_info), afterStep = input_zip),
    format = "file"
  ),
  targets::tar_target(
    extract_layout,
    IngestionRunStep(
      "EXTRACT_LAYOUT", start_run, table_info, IngestionExtractLayout(start_run, table_info),
      afterStep = list(extract_txt, input_zip)
    ),
    format = "file"
  ),
  # Ingestion: Staging
  targets::tar_target(
    read_layout,
    IngestionRunStep("READ_LAYOUT", start_run, table_info, IngestionReadLayout(extract_layout))
  ),
  targets::tar_target(
    stage_txt,
    IngestionRunStep("STAGE_TXT", start_run, table_info, IngestionStageTxt(table_info, extract_txt, read_layout))
  ),
  # Transformation: Cleansing
  targets::tar_target(
    cleanse_stage,
    IngestionRunStep("CLEANSE_STAGE", start_run, table_info,
      IngestionCleanseStage(table_info, read_layout, stage_txt),
      afterStep = extract_txt
    )
  ),
  targets::tar_target(
    read_constraints,
    IngestionRunStep(
      "READ_CONSTRAINTS", start_run, table_info, IngestionReadConstraints(table_info),
      afterStep = list(cleanse_stage, extract_txt)
    )
  ),
  # Transformation: Conforming
  targets::tar_target(
    validate_stage,
    IngestionRunStep(
      "VALIDATE_STAGE", start_run, table_info,
      IngestionValidateStage(start_run, table_info, read_layout, read_constraints, cleanse_stage),
      afterStep = extract_txt
    )
  ),
  targets::tar_target(
    conform_table,
    IngestionRunStep("CONFORM_TABLE", start_run, table_info,
      IngestionConformTable(table_info, read_constraints, validate_stage),
      afterStep = list(extract_txt, read_layout)
    )
  ),
  # Serving: Loading
  targets::tar_target(
    copy_load,
    IngestionRunStep("COPY_LOAD", start_run, table_info,
      IngestionCopyLoad(table_info, read_constraints, conform_table),
      afterStep = list(extract_txt, read_layout)
    )
  ),
  targets::tar_target(
    insert_table,
    IngestionRunStep("INSERT_TABLE", start_run, table_info,
      IngestionInsertTable(start_run, table_info, read_constraints, copy_load),
      afterStep = list(extract_txt, read_layout)
    )
  ),
  # Serving: Reconciling
  targets::tar_target(
    reconcile_table,
    IngestionRunStep("RECONCILE_TABLE", start_run, table_info,
      IngestionReconcileTable(table_info, read_constraints, insert_table),
      afterStep = list(extract_txt, read_layout)
    )
  ),
  targets::tar_target(
    seal_table,
    IngestionRunStep("SEAL_TABLE", start_run, table_info,
      IngestionSealTable(start_run, table_info, reconcile_table),
      afterStep = list(extract_txt, read_layout)
    )
  )
)

# Pipeline completo, com a telemetria em todos os passos
tarchetypes::tar_hook_outer(
  targets = list(
    # Orchestration: abertura da execucao
    targets::tar_target(start_run, IngestionStartRun(dataReferencia)),
    tableTargets,
    # Orchestration: fechamento da execucao, depois de todas as tabelas
    tarchetypes::tar_combine(
      finish_run,
      tableTargets[["seal_table"]],
      command = IngestionFinishRun(start_run, c(!!!.x))
    )
  ),
  hook = LogNodeRun(.x)
)
####
## Fim
#
