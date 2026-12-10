CreateDashboardExecution <- function(stepDurations, runEventIds, pipelineConfig){

  ## Sem store em disco nao ha duracao para mostrar
  if(nrow(stepDurations) == 0L){
    return(tagList(div(class = "gi-page-head", h2("Execução dos passos")),
      card(card_body(div(class = "gi-empty", "Nenhum store do targets encontrado.")))))
  }

  ## Passos na ordem do pipeline e duracao total de cada evento
  stepOrder <- tapply(stepDurations$STEP_ORDER, stepDurations$STEP_NAME, median)
  stepNames <- names(sort(stepOrder))
  runDurations <- stepDurations[stepDurations$ID_DI_LOAD_EVENT %in% runEventIds, , drop = FALSE]
  eventSeconds <- aggregate(SECONDS ~ ID_DI_LOAD_EVENT + TABLE_NAME + DATA_REFERENCIA,
    stepDurations, sum)
  eventSeconds$IS_RUN <- eventSeconds$ID_DI_LOAD_EVENT %in% runEventIds

  ## Indicadores da execucao
  runEvents <- eventSeconds[eventSeconds$IS_RUN, , drop = FALSE]
  runStepSeconds <- tapply(runDurations$SECONDS, runDurations$STEP_NAME, sum)
  slowestStep <- if(length(runStepSeconds) > 0L) names(which.max(runStepSeconds)) else "—"
  executionKpis <- div(
    class = "gi-kpis",
    CreateDashboardKpi("Pipelines nesta execução", nrow(runEvents), kpiStatus = "neutral"),
    CreateDashboardKpi("Tempo somado", sprintf("%s s", FormatDashboardNumber(sum(runEvents$SECONDS),
      1L)), "soma dos passos", "neutral"),
    CreateDashboardKpi("Pipeline mais longo", sprintf("%s s", FormatDashboardNumber(
      if(nrow(runEvents) > 0L) max(runEvents$SECONDS) else NA, 1L
    )), if(nrow(runEvents) > 0L) runEvents$TABLE_NAME[which.max(runEvents$SECONDS)], "neutral"),
    CreateDashboardKpi("Passo mais lento", sprintf("%s s", FormatDashboardNumber(
      if(length(runStepSeconds) > 0L) max(runStepSeconds) else NA, 1L
    )), slowestStep, "warning"),
    CreateDashboardKpi("Pipelines no histórico", nrow(eventSeconds), "stores em disco", "neutral")
  )

  ## Tempo de cada passo: nesta execucao e mediana do historico
  historyMedian <- tapply(stepDurations$SECONDS, stepDurations$STEP_NAME, median)
  stepChartData <- data.frame(
    STEP_NAME = rev(stepNames),
    RUN_SECONDS = round(as.numeric(runStepSeconds[rev(stepNames)]), 2),
    HISTORY_MEDIAN = round(as.numeric(historyMedian[rev(stepNames)]), 2)
  )
  stepChartData$RUN_SECONDS[is.na(stepChartData$RUN_SECONDS)] <- 0
  stepChart <- stepChartData |>
    e_charts(STEP_NAME, height = sprintf("%dpx", max(300, 30 * length(stepNames) + 80)),
      width = "100%") |>
    e_bar(RUN_SECONDS, name = "Nesta execução (soma das tabelas)",
      itemStyle = list(borderRadius = c(0, 4, 4, 0))) |>
    e_bar(HISTORY_MEDIAN, name = "Mediana histórica por pipeline",
      itemStyle = list(borderRadius = c(0, 4, 4, 0))) |>
    e_flip_coords() |>
    e_color(pipelineConfig$report_palette[c(1, 2)]) |>
    e_tooltip(trigger = "axis") |>
    e_legend(bottom = 0) |>
    e_grid(left = 8, right = 24, top = 8, bottom = 40, containLabel = TRUE)

  ## Estatisticas de cada passo em todo o historico
  stepStats <- data.frame(
    STEP_NAME = stepNames,
    RUN_COUNT = as.numeric(table(stepDurations$STEP_NAME)[stepNames]),
    MEDIAN_SECONDS = as.numeric(historyMedian[stepNames]),
    P90_SECONDS = as.numeric(tapply(stepDurations$SECONDS, stepDurations$STEP_NAME,
      quantile, probs = 0.9, names = FALSE)[stepNames]),
    MAX_SECONDS = as.numeric(
      tapply(stepDurations$SECONDS, stepDurations$STEP_NAME, max)[stepNames]
    ),
    ERROR_COUNT = as.numeric(
      tapply(stepDurations$HAS_ERROR, stepDurations$STEP_NAME, sum)[stepNames]
    )
  )
  maxMedian <- max(stepStats$MEDIAN_SECONDS)
  secondsDef <- colDef(align = "right", cell = function(seconds) FormatDashboardNumber(seconds, 2L))
  stepTable <- reactable(
    stepStats,
    columns = list(
      STEP_NAME = colDef(name = "Passo", minWidth = 170,
        cell = function(stepName) span(class = "gi-mono", stepName)),
      RUN_COUNT = colDef(name = "Execuções", width = 100, align = "right"),
      MEDIAN_SECONDS = colDef(name = "Mediana (s)", minWidth = 160,
        cell = function(seconds){
          CreateDashboardBarCell(seconds, maxMedian, FormatDashboardNumber(seconds, 2L))
        }),
      P90_SECONDS = colDef(name = "P90 (s)", align = "right", cell = secondsDef$cell),
      MAX_SECONDS = colDef(name = "Máximo (s)", align = "right", cell = secondsDef$cell),
      ERROR_COUNT = colDef(name = "Erros", width = 80, align = "right")
    ),
    highlight = TRUE,
    compact = TRUE,
    pagination = FALSE
  )

  ## Duracao de cada pipeline, do mais recente ao mais antigo
  eventSeconds <- eventSeconds[order(eventSeconds$IS_RUN, eventSeconds$SECONDS,
    decreasing = TRUE), , drop = FALSE]
  eventSeconds$MONTH <- substr(eventSeconds$DATA_REFERENCIA, 1, 7)
  eventSeconds$IN_RUN <- ifelse(eventSeconds$IS_RUN, "Sim", "")
  maxSeconds <- max(eventSeconds$SECONDS)
  eventTable <- reactable(
    eventSeconds[c("TABLE_NAME", "MONTH", "IN_RUN", "SECONDS")],
    columns = list(
      TABLE_NAME = colDef(name = "Tabela", minWidth = 140),
      MONTH = colDef(name = "Mês", width = 85),
      IN_RUN = colDef(name = "Nesta execução", width = 130, align = "center"),
      SECONDS = colDef(name = "Duração (s)", minWidth = 180, cell = function(seconds){
        CreateDashboardBarCell(seconds, maxSeconds, FormatDashboardNumber(seconds, 1L))
      })
    ),
    highlight = TRUE,
    compact = TRUE,
    defaultPageSize = 10
  )

  tagList(
    div(class = "gi-page-head", h2("Execução dos passos"),
      div(class = "gi-meta", "Duração registrada no store do targets de cada evento")),
    executionKpis,
    layout_columns(
      fill = FALSE,
      col_widths = c(6, 6),
      card(card_header("Tempo por passo"), card_body(stepChart)),
      card(card_header("Passos em todo o histórico"), card_body(stepTable))
    ),
    card(card_header("Duração de cada pipeline"), card_body(eventTable))
  )
}
####
## Fim
#
