#' @title Registrar a execução da ingestão em DI_INGEST_RUN
#'
#' @usage
#' Publish_DI_INGEST_RUN(dataReferencia, ingestRunId, sourceKind, runReason)
#'
#' @description
#' Grava no Oracle a linha da execução da ingestão em \code{DI_INGEST_RUN}, cujo
#' identificador liga manifestos, auditoria e perfil de todas as tabelas da execução.
#'
#' @details
#' A gravação usa o template \code{oracle_insert_DI_INGEST_RUN.sql} por
#' \code{DuckdbOracleExecuteTemplate()}.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(Publish_DI_INGEST_RUN, code = FALSE), "Publish_DI_INGEST_RUN")`
#'
#' @param dataReferencia Data do mês de referência da execução (primeiro dia do mês).
#' @param ingestRunId Texto com o UUID v7 da execução (\code{ID_DI_INGEST_RUN}).
#' @param sourceKind Texto com a origem dos arquivos da execução.
#' @param runReason Texto com o motivo da execução.
#'
#' @return \code{invisible(TRUE)} ao concluir a gravação.
#'
#' @seealso \code{\link{IngestCurrent}}, \code{\link{CreateManifest}}
#'
#' @references
#' Davis, K. R.; Peabody, B.; Leach, P. (2024). RFC 9562: Universally Unique
#' IDentifiers (UUIDs). \url{https://www.rfc-editor.org/rfc/rfc9562}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' Publish_DI_INGEST_RUN(
#'   dataReferencia = ConfigGet("data_referencia"),
#'   ingestRunId = ingestRunId,
#'   sourceKind = "CURRENT",
#'   runReason = "NEW_MONTH"
#' )
#' }
#'
#' @export
Publish_DI_INGEST_RUN <- function(dataReferencia, ingestRunId, sourceKind, runReason){

  ## Registra a execucao no Oracle
  DuckdbOracleExecuteTemplate(
    fileTemplate = "oracle_insert_DI_INGEST_RUN.sql",
    tagsTemplate = list(
      tag_data_referencia = as.character(dataReferencia),
      tag_ingest_run_id = ingestRunId,
      tag_source_kind = sourceKind,
      tag_run_reason = runReason
    )
  )

  # Retorna TRUE: execucao registrada
  return(invisible(TRUE))
}
####
## Fim
#
