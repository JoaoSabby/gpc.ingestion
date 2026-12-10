ReadIngestionHistory <- function(pipelineConfig){

  ## Eventos de todo o historico, com o manifesto e o nome da tabela
  loadEvents <- DuckdbOracleQuery(
    TemplateRead(fileTemplate = "oracle_select_DI_LOAD_EVENT_HISTORY.sql")
  )
  eventColumns <- c(
    "ID_DI_LOAD_EVENT", "TABLE_NAME", "DATA_REFERENCIA", "IS_CURRENT", "EVENT_REASON"
  )

  ## Nao conformidades de todo o historico, agregadas por evento e restricao
  auditSummary <- merge(
    loadEvents[eventColumns],
    DuckdbOracleQuery(TemplateRead(fileTemplate = "oracle_select_DI_LOAD_AUDIT_SUMMARY.sql")),
    by = "ID_DI_LOAD_EVENT"
  )

  ## Combinacoes de restricoes violadas na mesma linha, para o grafico UpSet
  auditCombinations <- merge(
    loadEvents[eventColumns],
    DuckdbOracleQuery(TemplateRead(fileTemplate = "oracle_select_DI_LOAD_AUDIT_COMBINATION.sql")),
    by = "ID_DI_LOAD_EVENT"
  )

  ## Amostra das linhas reprovadas de cada evento
  auditSample <- merge(
    loadEvents[eventColumns],
    DuckdbOracleQuery(TemplateRender(
      fileTemplate = "oracle_select_DI_LOAD_AUDIT_SAMPLE.sql",
      tagsTemplate = list(tag_sample_lines = pipelineConfig$report_audit_sample_lines)
    )),
    by = "ID_DI_LOAD_EVENT"
  )

  ## Perfil das colunas nos ultimos meses
  profileHistory <- DuckdbOracleQuery(TemplateRender(
    fileTemplate = "oracle_select_DI_LOAD_PROFILE_HISTORY.sql",
    tagsTemplate = list(tag_history_months = pipelineConfig$report_profile_months)
  ))

  list(
    loadEvents = loadEvents,
    auditSummary = auditSummary,
    auditCombinations = auditCombinations,
    auditSample = auditSample,
    profileHistory = profileHistory
  )
}
####
## Fim
#
