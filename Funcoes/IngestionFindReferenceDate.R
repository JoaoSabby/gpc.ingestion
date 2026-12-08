#' @title Decidir o mês de referência da execução
#'
#' @usage
#' IngestionFindReferenceDate(pathInput = IngestionGetPaths()$input)
#'
#' @description
#' Decide o mês a carregar pela regra de consecutividade e confere se os dois ZIPs do mês
#' estão na entrada.
#'
#' @param pathInput Texto com a pasta dos ZIPs de entrada.
#'
#' @details
#' A decisão usa a última execução registrada em `DI_LOAD_RUN`:
#'
#' 1. Execução em aberto (`RUNNING`): o mês dela. É uma reexecução.
#' 1. Última execução `COMPLETE`: o mês seguinte.
#' 1. Nenhum registro: o mês mais antigo com ZIP na entrada.
#'
#' Os dois ZIPs do mês escolhido (`bdqv01` e `bdqv02`) precisam estar na entrada; se
#' faltar algum, a função para com aviso, antes de qualquer registro. ZIPs de meses
#' posteriores ficam na entrada para as próximas execuções.
#'
#' @section Fluxo lógico:
#' 1. Lista os ZIPs da entrada e extrai a data do nome.
#' 1. Lê a última execução.
#' 1. Aplica a regra acima.
#' 1. Confere os dois ZIPs do mês.
#'
#' @section Estrutura da função:
#' `r flow_embed(
#'   flow_view(IngestionFindReferenceDate, prefix = "#", code = FALSE, narrow = TRUE),
#'   "IngestionFindReferenceDate_fluxo"
#' )`
#'
#' @section Funções chamadas:
#' `r flow_embed(
#'   flow_view_deps(
#'     IngestionFindReferenceDate, max_depth = 2, show_imports = "packages", lines = FALSE
#'   ),
#'   "IngestionFindReferenceDate_dependencias"
#' )`
#'
#' @returns Objeto `Date` com o primeiro dia do mês de referência.
#'
#' @examples
#' \dontrun{
#' IngestionFindReferenceDate()
#' }
#'
#' @seealso \code{\link{IngestionStartRun}}, \code{\link{IngestionNameZipFile}}
#'
#' @references
#' Plano de produção, seção 5 (data de referência).
#'
#' @importFrom cli cli_abort
#' @export
IngestionFindReferenceDate <- function(pathInput = IngestionGetPaths()$input) {

  # ZIPs presentes na entrada e a data de cada um
  zipNames <- list.files(pathInput, pattern = "^bdqv0[12]_[0-9]{8}\\.zip$")
  zipDates <- as.Date(sub("^bdqv0[12]_([0-9]{8})\\.zip$", "\\1", zipNames), "%Y%m%d")

  # Ultima execucao registrada
  lastRun <- DuckdbGetQuery(TemplateRender(
    fileTemplate = "duckdb_select_DI_LOAD_RUN_LAST.sql.template",
    tagsTemplate = list()
  ))
  hasRun <- nrow(lastRun) == 1L
  isOpen <- hasRun && identical(lastRun$RUN_STATE, "RUNNING")

  # Sem registro e sem ZIP nao ha o que carregar
  if (!hasRun && length(zipDates) == 0L) {
    cli::cli_abort("Nenhum ZIP na entrada {.path {pathInput}} e nenhuma execução registrada.")
  }

  # Regra de consecutividade: reexecucao, mes seguinte ou primeiro mes da entrada
  lastDate <- if (hasRun) as.Date(lastRun$DATA_REFERENCIA) else NULL
  dataReferencia <- if (isOpen) {
    lastDate
  } else if (hasRun) {
    seq(lastDate, by = "month", length.out = 2L)[2L]
  } else {
    min(zipDates)
  }

  # Os dois ZIPs do mes precisam estar na entrada
  expectedZips <- IngestionNameZipFile(1:2, dataReferencia)
  missingZips <- setdiff(expectedZips, zipNames)
  if (length(missingZips) > 0L) {
    cli::cli_abort(c(
      "Faltam ZIPs do mês {format(dataReferencia, '%Y-%m')} na entrada {.path {pathInput}}.",
      "x" = "Ausentes: {.file {missingZips}}."
    ))
  }

  dataReferencia
}
####
## Fim
#
