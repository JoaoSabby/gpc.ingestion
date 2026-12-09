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
#' O pipeline e montado por `BuildPipeline()`, que reflete a organizacao conceitual:
#' `BuildPipelineBegin()` -> `BuildPipelineIngestion()` -> `BuildPipelineTransformation()`
#' -> `BuildPipelineServing()` -> `BuildPipelineFinish()`. Cada fase e um
#' `tarchetypes::tar_plan()` mapeado por tabela.
#'
#' Estrutura:
#'
#' 1. `start_run`: abre ou reabre a execução (`START_RUN`).
#' 1. Um ramo por tabela de `DI_LOAD_MAPPING` (`tar_map()`), com `table_info`, `input_zip` (ZIP
#'     do lote, `format = "file"`) e os doze
#'     passos, em ordem: `EXTRACT_TXT`, `EXTRACT_LAYOUT`, `READ_LAYOUT`, `STAGE_TXT`,
#'     `CLEANSE_STAGE`, `READ_CONSTRAINTS`, `VALIDATE_STAGE`, `CONFORM_TABLE`,
#'     `COPY_LOAD`, `INSERT_TABLE`, `RECONCILE_TABLE` e `SEAL_TABLE`. Cada passo roda
#'     dentro de `RunStep()`, que registra início, fim ou falha no manifesto.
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
#' {{< include /authors/authors.qmd >}}

# Funcoes corporativas, funcoes gerais novas e funcoes do ingestion
targets::tar_source(c(
  Sys.getenv("R_DIR_GERAIS", "/soft/bdq/link/ufrgs/gpc.gerais/Funcoes"),
  "gpc.gerais/Funcoes",
  "Funcoes"
))

# Erro em uma tabela nao para as outras
targets::tar_option_set(error = "trim")

BuildPipeline()
####
## Fim
#
