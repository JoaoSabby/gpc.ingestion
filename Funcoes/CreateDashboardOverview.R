CreateDashboardOverview <- function(ingestionResults, taskRunId, loadEvents, pipelineConfig){

  ## Resultado da execucao com o nome da tabela, com as falhas primeiro
  tableNames <- loadEvents$TABLE_NAME[match(ingestionResults$TABLE_CODE, loadEvents$TABLE_CODE)]
  runResults <- data.frame(
    TABLE_NAME = ifelse(is.na(tableNames), ingestionResults$TABLE_CODE, tableNames),
    MONTH = substr(ingestionResults$DATA_REFERENCIA, 1, 7),
    LOAD_STATUS = ingestionResults$LOAD_STATUS,
    LOADED_ROW_COUNT = ingestionResults$LOADED_ROW_COUNT,
    MESSAGE = ingestionResults$MESSAGE
  )
  runResults <- runResults[order(match(runResults$LOAD_STATUS, c("FAIL", "COMPLETE", "SKIPPED")),
    runResults$TABLE_NAME), , drop = FALSE]
  isRunEvent <- loadEvents$ID_DI_LOAD_EVENT %in% ingestionResults$ID_DI_LOAD_EVENT
  runEvents <- loadEvents[isRunEvent & !is.na(loadEvents$ID_DI_LOAD_MANIFEST), , drop = FALSE]
  statusLabels <- c(COMPLETE = "Carregada", SKIPPED = "Pulada", FAIL = "Falhou")
  statusClasses <- c(COMPLETE = "good", SKIPPED = "neutral", FAIL = "critical")

  ## Indicadores da execucao
  statusCounts <- table(factor(runResults$LOAD_STATUS, levels = names(statusLabels)))
  totalRows <- sum(runEvents$TOTAL_ROW_COUNT)
  rejectedRows <- sum(runEvents$REJECTED_ROW_COUNT)
  runKpis <- div(
    class = "gi-kpis",
    CreateDashboardKpi("Tabelas", nrow(runResults), "nesta execução"),
    CreateDashboardKpi("Carregadas", statusCounts[["COMPLETE"]], kpiStatus = "good"),
    CreateDashboardKpi("Puladas", statusCounts[["SKIPPED"]], "mês já carregado", "neutral"),
    CreateDashboardKpi(
      "Falhas", statusCounts[["FAIL"]],
      kpiStatus = if(statusCounts[["FAIL"]] > 0L) "critical" else "good"
    ),
    CreateDashboardKpi("Linhas carregadas", FormatDashboardNumber(sum(runEvents$LOADED_ROW_COUNT))),
    CreateDashboardKpi(
      "Linhas rejeitadas", FormatDashboardNumber(rejectedRows),
      sprintf("%s%% das lidas", FormatDashboardNumber(
        if(totalRows > 0) 100 * rejectedRows / totalRows else NA, 2L
      )),
      if(rejectedRows > 0) "warning" else "good"
    )
  )

  ## Indicadores do historico acumulado
  isReload <- !loadEvents$EVENT_REASON %in% c("NEW_MONTH", "HISTORY_LOAD")
  historyKpis <- div(
    class = "gi-kpis",
    CreateDashboardKpi("Tabelas no histórico", length(unique(loadEvents$TABLE_NAME)),
      kpiStatus = "neutral"),
    CreateDashboardKpi("Meses carregados", nrow(unique(
      loadEvents[!is.na(loadEvents$ID_DI_LOAD_MANIFEST), c("TABLE_NAME", "DATA_REFERENCIA")]
    )), "tabela × mês", "neutral"),
    CreateDashboardKpi("Eventos", nrow(loadEvents), kpiStatus = "neutral"),
    CreateDashboardKpi("Recargas justificadas", sum(isReload), kpiStatus = "neutral"),
    CreateDashboardKpi(
      "Linhas carregadas", FormatDashboardNumber(sum(
        loadEvents$LOADED_ROW_COUNT[loadEvents$IS_CURRENT == 1], na.rm = TRUE
      )), "versão vigente de cada mês", "neutral"
    )
  )

  ## Linhas validas e rejeitadas por tabela nesta execucao
  volumeChart <- if(nrow(runEvents) == 0L){
    div(class = "gi-empty", "Nenhuma tabela carregada nesta execução.")
  } else {
    runEvents$TABLE_LABEL <- paste(runEvents$TABLE_NAME, substr(runEvents$DATA_REFERENCIA, 1, 7))
    runEvents |>
      e_charts(TABLE_LABEL, height = "320px", width = "100%") |>
      e_bar(VALID_ROW_COUNT, name = "Válidas", stack = "linhas") |>
      e_bar(REJECTED_ROW_COUNT, name = "Rejeitadas", stack = "linhas",
        itemStyle = list(borderRadius = c(0, 4, 4, 0))) |>
      e_flip_coords() |>
      e_color(pipelineConfig$report_palette[c(1, 8)]) |>
      e_tooltip(trigger = "axis") |>
      e_legend(bottom = 0) |>
      e_grid(left = 8, right = 24, top = 16, bottom = 40, containLabel = TRUE)
  }

  ## Resultado de cada tabela nesta execucao
  resultTable <- reactable(
    runResults,
    columns = list(
      TABLE_NAME = colDef(name = "Tabela", minWidth = 140),
      MONTH = colDef(name = "Mês", width = 90),
      LOAD_STATUS = colDef(name = "Status", width = 120, cell = function(statusValue){
        span(class = paste0("gi-pill is-", statusClasses[[statusValue]]),
          statusLabels[[statusValue]])
      }),
      LOADED_ROW_COUNT = colDef(name = "Linhas carregadas", width = 150, align = "right",
        cell = function(rowCount) FormatDashboardNumber(rowCount)),
      MESSAGE = colDef(name = "Mensagem", minWidth = 220)
    ),
    highlight = TRUE,
    compact = TRUE,
    defaultPageSize = 15
  )

  tagList(
    div(
      class = "gi-page-head",
      h2("Última execução"),
      div(class = "gi-meta", sprintf(
        "Execução %s · %s · gerado em %s", taskRunId,
        paste(unique(runResults$MONTH), collapse = ", "), format(Sys.time(), "%d/%m/%Y %H:%M")
      ))
    ),
    runKpis,
    layout_columns(
      fill = FALSE,
      col_widths = c(5, 7),
      card(card_header("Linhas lidas por tabela"), card_body(volumeChart)),
      card(card_header("Resultado por tabela"), card_body(resultTable))
    ),
    div(class = "gi-page-head", h2("Histórico acumulado")),
    historyKpis
  )
}
####
## Fim
#
