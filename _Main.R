#' @title Execução da importação mensal
#'
#' @description
#' Ponto de entrada da importação mensal: decide o mês de referência, executa o pipeline
#' `targets` no store do mês e informa a situação de cada tabela ao final.
#'
#' @details
#' Executar a partir da pasta do projeto (`/soft/bdq/link/ufrgs/gpc.ingestion`), por
#' exemplo com `Rscript _Main.R` ou pelo RStudio com a pasta do projeto como diretório
#' de trabalho.
#'
#' 1. `IngestionFindReferenceDate()` decide o mês: o da execução em aberto (reexecução),
#'     o seguinte ao último concluído ou, sem registro, o mais antigo da entrada.
#' 1. O mês é passado ao pipeline em `INGESTION_DATA_REFERENCIA`, e o store fica em
#'     `/soft/bdq/data/ufrgs/gpc.ingestion/YYYYMM`.
#' 1. `targets::tar_make()` executa o pipeline. Um erro de tabela não interrompe as
#'     outras e fica registrado no manifesto.
#' 1. Ao final, a situação é lida de `DI_LOAD_RUN` e `DI_LOAD_MANIFEST`. Com a execução
#'     concluída, uma mensagem confirma; com tabelas pendentes, o script lista cada
#'     tabela, o passo e a mensagem, e termina com erro.
#'
#' Para continuar uma execução interrompida, basta rodar este script de novo: cada
#' tabela recomeça no passo em que parou.
#'
#' @references
#' Plano de produção, seções 5, 7 e 11.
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

# Mes de referencia e store do mes
dataReferencia <- IngestionFindReferenceDate()
pathStore <- file.path(IngestionGetPaths()$store, format(dataReferencia, "%Y%m"))
Sys.setenv(INGESTION_DATA_REFERENCIA = format(dataReferencia))
cli::cli_inform("Importação do mês {format(dataReferencia, '%Y-%m')}; store {.path {pathStore}}.")

# Executa o pipeline; o erro geral e guardado para o relatorio final
pipelineError <- tryCatch(
  {
    targets::tar_make(store = pathStore)
    NULL
  },
  error = function(makeError) makeError
)

# Situacao da execucao e de cada tabela no Oracle
runStatus <- DuckdbGetQuery(TemplateRender(
  fileTemplate = "duckdb_select_DI_LOAD_RUN_STATUS.sql.template",
  tagsTemplate = list(tag_data_reference_date = format(dataReferencia))
))

# Execucao concluida: confirma e encerra
if (nrow(runStatus) > 0L && all(runStatus$RUN_STATE == "COMPLETE")) {
  cli::cli_alert_success("Execução de {format(dataReferencia, '%Y-%m')} concluída: {nrow(runStatus)} tabelas.")
  # Erro do pipeline com a execucao ja concluida e apenas informado
  if (!is.null(pipelineError)) {
    cli::cli_warn("O pipeline terminou com erro após a conclusão: {conditionMessage(pipelineError)}")
  }
} else {
  # Execucao em aberto: lista as tabelas pendentes e encerra com erro
  pendingTables <- runStatus[is.na(runStatus$LOAD_STATUS) | runStatus$LOAD_STATUS != "COMPLETE" |
                               runStatus$LOAD_STEP != "CLOSE_TABLE", , drop = FALSE]
  pendingLines <- sprintf(
    "%s: %s %s %s", pendingTables$TABLE_CODE, pendingTables$LOAD_STEP, pendingTables$LOAD_STATUS,
    ifelse(is.na(pendingTables$ERROR_MESSAGE), "", pendingTables$ERROR_MESSAGE)
  )
  generalError <- if (is.null(pipelineError)) character(0) else conditionMessage(pipelineError)

  # Chaves nas mensagens de erro sao escapadas para o cli nao interpreta-las
  pendingLines <- gsub("}", "}}", gsub("{", "{{", pendingLines, fixed = TRUE), fixed = TRUE)
  generalError <- gsub("}", "}}", gsub("{", "{{", generalError, fixed = TRUE), fixed = TRUE)
  cli::cli_abort(c(
    "Execução de {format(dataReferencia, '%Y-%m')} em aberto. Rode o {.file _Main.R} de novo após corrigir.",
    stats::setNames(pendingLines, rep("x", length(pendingLines))),
    stats::setNames(generalError, rep("!", length(generalError)))
  ))
}
####
## Fim
#
