#' @title Abrir ou reabrir a execução do mês
#'
#' @usage
#' IngestionStartRun(dataReferencia)
#'
#' @description
#' Passo `START_RUN` (fase Orchestration, etapa Running). Abre a execução do mês em
#' `DI_LOAD_RUN` ou, na reexecução, devolve a execução que está em aberto.
#'
#' @param dataReferencia Objeto `Date` de comprimento 1 com o primeiro dia do mês, como
#'   devolvido por `IngestionFindReferenceDate()`.
#'
#' @details
#' Só existe uma execução em aberto por vez, e uma execução por mês (restrições de
#' `DI_LOAD_RUN`). Se a execução em aberto for de outro mês, a função para com erro.
#' A nova execução recebe um UUIDv7 e o estado `RUNNING`.
#'
#' @section Fluxo lógico:
#' 1. Lê a última execução.
#' 1. Em aberto e do mesmo mês: devolve a execução existente.
#' 1. Em aberto e de outro mês: para com erro.
#' 1. Caso contrário: gera o identificador e insere a execução.
#'
#' @section Estrutura da função:
#' `r flow_embed(
#'   flow_view(IngestionStartRun, prefix = "#", code = FALSE, narrow = TRUE),
#'   "IngestionStartRun_fluxo"
#' )`
#'
#' @section Funções chamadas:
#' `r flow_embed(
#'   flow_view_deps(
#'     IngestionStartRun, max_depth = 2, show_imports = "packages", lines = FALSE
#'   ),
#'   "IngestionStartRun_dependencias"
#' )`
#'
#' @returns Lista com `id` (texto, `ID_DI_LOAD_RUN`) e `data_referencia` (`Date`).
#'
#' @examples
#' \dontrun{
#' run <- IngestionStartRun(as.Date("2026-09-01"))
#' }
#'
#' @seealso \code{\link{IngestionFinishRun}}, \code{\link{IngestionFindReferenceDate}}
#'
#' @references
#' OpenLineage, run states. \url{https://openlineage.io/docs/spec/run-cycle/}
#'
#' @importFrom cli cli_abort
#' @export
IngestionStartRun <- function(dataReferencia) {

  # Valida a data do mes
  if (!inherits(dataReferencia, "Date") || length(dataReferencia) != 1L || is.na(dataReferencia)) {
    cli::cli_abort("{.arg dataReferencia} deve ser uma data.")
  }

  # Ultima execucao registrada
  lastRun <- DuckdbGetQuery(TemplateRender(
    fileTemplate = "duckdb_select_DI_LOAD_RUN_LAST.sql.template",
    tagsTemplate = list()
  ))
  isOpen <- nrow(lastRun) == 1L && identical(lastRun$RUN_STATE, "RUNNING")

  # Reexecucao: devolve a execucao em aberto do mesmo mes
  if (isOpen && as.Date(lastRun$DATA_REFERENCIA) == dataReferencia) {
    return(list(id = lastRun$ID_DI_LOAD_RUN, data_referencia = dataReferencia))
  }

  # Execucao em aberto de outro mes impede abrir uma nova
  if (isOpen) {
    cli::cli_abort("Há uma execução em aberto para {as.Date(lastRun$DATA_REFERENCIA)}.")
  }

  # Abre a execucao do mes com um novo UUIDv7
  runId <- DuckdbGetQuery(TemplateRender(
    fileTemplate = "duckdb_select_UUIDV7.sql.template",
    tagsTemplate = list()
  ))$ID
  DuckdbOracleExecute(TemplateRender(
    fileTemplate = "oracle_insert_DI_LOAD_RUN.sql.template",
    tagsTemplate = list(
      tag_run_id = runId,
      tag_data_reference_date = format(dataReferencia),
      tag_executed_by = Sys.info()[["user"]],
      tag_host_name = Sys.info()[["nodename"]]
    )
  ))

  list(id = runId, data_referencia = dataReferencia)
}
####
## Fim
#
