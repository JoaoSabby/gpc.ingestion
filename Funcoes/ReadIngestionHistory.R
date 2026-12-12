ReadIngestionHistory <- function(pipelineConfig){

  ## Le os eventos de todo o historico, com o manifesto e o nome da tabela
  loadEvents <- DuckdbOracleQuery(
    TemplateRead(fileTemplate = "oracle_select_DI_LOAD_EVENT_HISTORY.sql")
  ) |>
    as_tibble()

  # Colunas do evento levadas para as tabelas de nao conformidade
  eventColumns <- loadEvents |>
    select(ID_DI_LOAD_EVENT, TABLE_NAME, DATA_REFERENCIA, IS_CURRENT, EVENT_REASON)

  ## Agrega as nao conformidades de todo o historico por evento e restricao
  auditSummary <- Db("DI_LOAD_AUDIT", exibirTabela = FALSE) |>
    count(
      ID_DI_LOAD_EVENT,
      CONSTRAINT_NAME,
      CONSTRAINT_TYPE,
      SEVERITY,
      COLUMN_NAME,
      name = "QTD_LINES"
    ) |>
    arrange(ID_DI_LOAD_EVENT, desc(QTD_LINES)) |>
    collect() |>
    inner_join(
      y  = eventColumns,
      by = "ID_DI_LOAD_EVENT"
    )

  ## Le as combinacoes de restricoes violadas na mesma linha, para o grafico UpSet
  auditCombinations <- DuckdbOracleQuery(
    TemplateRead(fileTemplate = "oracle_select_DI_LOAD_AUDIT_COMBINATION.sql")
  ) |>
    as_tibble() |>
    inner_join(
      y  = eventColumns,
      by = "ID_DI_LOAD_EVENT"
    )

  ## Le a amostra das linhas reprovadas de cada evento
  auditSample <- Db("DI_LOAD_AUDIT", exibirTabela = FALSE) |>
    filter(SEVERITY == "ERROR") |>
    group_by(ID_DI_LOAD_EVENT) |>
    filter(dense_rank(LINE_NUMBER) <= !!pipelineConfig$report_audit_sample_lines) |>
    ungroup() |>
    select(
      ID_DI_LOAD_EVENT,
      LINE_NUMBER,
      CONSTRAINT_NAME,
      CONSTRAINT_TYPE,
      COLUMN_NAME,
      OBSERVED_VALUE
    ) |>
    arrange(ID_DI_LOAD_EVENT, LINE_NUMBER, CONSTRAINT_NAME) |>
    collect() |>
    inner_join(
      y  = eventColumns,
      by = "ID_DI_LOAD_EVENT"
    )

  ## Le o perfil das colunas nos ultimos meses

  # Primeiro mes exibido, contado a partir do primeiro dia do mes atual
  firstMonth <- floor_date(today(), unit = "month") - months(pipelineConfig$report_profile_months)

  # Perfil dos meses exibidos, com a data de referencia em texto
  profileHistory <- Db("DI_LOAD_PROFILE", exibirTabela = FALSE) |>
    filter(DATA_REFERENCIA >= !!firstMonth) |>
    select(-ID_DI_LOAD_MANIFEST, -PROFILED_AT) |>
    arrange(TABLE_NAME, DATA_REFERENCIA, COLUMN_NAME) |>
    collect() |>
    mutate(DATA_REFERENCIA = as.character(as.Date(DATA_REFERENCIA)))

  ## Junta as leituras
  ingestionHistory <- list(
    loadEvents        = loadEvents,
    auditSummary      = auditSummary,
    auditCombinations = auditCombinations,
    auditSample       = auditSample,
    profileHistory    = profileHistory
  )

  # Retorna o historico usado pelo painel
  return(ingestionHistory)
}
####
## Fim
#
