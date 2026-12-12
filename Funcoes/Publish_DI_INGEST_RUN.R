Publish_DI_INGEST_RUN <- function(ingestRunId, sourceKind, runReason){

  ## Registra a execucao no Oracle
  DuckdbOracleExecute(
    TemplateRender(
      fileTemplate = "oracle_insert_DI_INGEST_RUN.sql",
      tagsTemplate = list(
        tag_ingest_run_id = ingestRunId,
        tag_source_kind   = sourceKind,
        tag_run_reason    = runReason
      )
    )
  )

  # Retorna TRUE: execucao registrada
  return(invisible(TRUE))
}
####
## Fim
#
