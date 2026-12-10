CreateDashboardDrift <- function(profileDrift, tableNames, pipelineConfig){

  ## Situacao de cada metrica no mes frente a faixa de Tukey do historico
  minMonths <- pipelineConfig$report_drift_min_months
  profileDrift$MONTH <- substr(profileDrift$DATA_REFERENCIA, 1, 7)
  profileDrift$DRIFT_STATUS <- ifelse(
    profileDrift$MONTH_COUNT < minMonths, "SHORT",
    ifelse(profileDrift$IS_DRIFT, "OUT", "IN")
  )
  statusLabels <- c(OUT = "Fora da faixa", IN = "Dentro da faixa", SHORT = "Histórico curto")
  statusClasses <- c(OUT = "critical", IN = "good", SHORT = "neutral")

  CreateDashboardTablePanels(tableNames, function(tableName){
    tableDrift <- profileDrift[profileDrift$TABLE_NAME == tableName, , drop = FALSE]
    if(nrow(tableDrift) == 0L){
      return(tagList(div(class = "gi-page-head", h2(tableName)),
        card(card_body(div(class = "gi-empty", "Sem perfil para acompanhar o drift.")))))
    }
    driftMonths <- sort(unique(tableDrift$MONTH))
    lastMonth <- tail(driftMonths, 1)
    hasHistory <- length(driftMonths) >= minMonths

    ## Indicadores do ultimo mes
    lastDrift <- tableDrift[tableDrift$MONTH == lastMonth, , drop = FALSE]
    lastDrift <- lastDrift[order(match(lastDrift$DRIFT_STATUS, c("OUT", "IN", "SHORT"))), ,
      drop = FALSE]
    tableKpis <- div(
      class = "gi-kpis",
      CreateDashboardKpi("Meses no histórico", length(driftMonths),
        sprintf("destaque a partir de %d", minMonths), if(hasHistory) "good" else "neutral"),
      CreateDashboardKpi("Métricas fora da faixa", sum(lastDrift$DRIFT_STATUS == "OUT"), lastMonth,
        if(any(lastDrift$DRIFT_STATUS == "OUT")) "critical" else "good"),
      CreateDashboardKpi("Colunas com drift", length(unique(
        lastDrift$COLUMN_NAME[lastDrift$DRIFT_STATUS == "OUT"]
      )), lastMonth, "neutral"),
      CreateDashboardKpi("Meses com drift", length(unique(
        tableDrift$MONTH[tableDrift$DRIFT_STATUS == "OUT"]
      )), "em todo o histórico", "neutral")
    )

    ## Mapa de calor: metricas fora da faixa por coluna e mes
    tableDrift$DRIFT_COUNT <- as.integer(tableDrift$DRIFT_STATUS == "OUT")
    tableDrift$HAS_HISTORY <- as.integer(tableDrift$DRIFT_STATUS != "SHORT")
    driftCells <- aggregate(cbind(DRIFT_COUNT, HAS_HISTORY) ~ COLUMN_NAME + MONTH, tableDrift, sum)
    driftCells$DRIFT_COUNT[driftCells$HAS_HISTORY == 0L] <- -1L
    heatmapChart <- driftCells |>
      e_charts(MONTH, height = sprintf("%dpx",
        max(240, 24 * length(unique(driftCells$COLUMN_NAME)) + 90)), width = "100%") |>
      e_heatmap(COLUMN_NAME, DRIFT_COUNT, itemStyle = list(borderColor = "#ffffff",
        borderWidth = 2, borderRadius = 3)) |>
      e_visual_map(DRIFT_COUNT, type = "piecewise", orient = "horizontal", left = "center",
        bottom = 0, pieces = list(
          list(value = -1, label = "histórico curto", color = "#eceff3"),
          list(value = 0, label = "nenhuma", color = "#e3f6e6"),
          list(min = 1, max = 1, label = "1 métrica", color = "#f18a59"),
          list(min = 2, label = "2 ou mais", color = "#dc3c3d")
        )) |>
      e_tooltip() |>
      e_grid(left = 8, right = 16, top = 8, bottom = 64, containLabel = TRUE)

    ## Evolucao do percentual de nulos das colunas que tem nulos, ate oito series
    nullDrift <- tableDrift[tableDrift$METRIC_NAME == "% nulos", , drop = FALSE]
    nullColumns <- names(sort(tapply(nullDrift$METRIC_VALUE, nullDrift$COLUMN_NAME, max),
      decreasing = TRUE))
    nullColumns <- head(nullColumns[tapply(nullDrift$METRIC_VALUE, nullDrift$COLUMN_NAME,
      max)[nullColumns] > 0], 8)
    nullChart <- if(length(nullColumns) == 0L){
      div(class = "gi-empty", "Nenhuma coluna com nulos no período.")
    } else {
      nullWide <- reshape(
        nullDrift[nullDrift$COLUMN_NAME %in% nullColumns,
          c("MONTH", "COLUMN_NAME", "METRIC_VALUE")],
        idvar = "MONTH", timevar = "COLUMN_NAME", direction = "wide"
      )
      names(nullWide) <- sub("^METRIC_VALUE\\.", "", names(nullWide))
      nullWide <- nullWide[order(nullWide$MONTH), c("MONTH", nullColumns), drop = FALSE]
      Reduce(
        function(lineChart, columnName){
          e_line_(lineChart, columnName, symbolSize = 8, lineStyle = list(width = 2))
        },
        nullColumns,
        e_charts(nullWide, MONTH, height = "300px", width = "100%")
      ) |>
        e_color(pipelineConfig$report_palette[seq_along(nullColumns)]) |>
        e_tooltip(trigger = "axis") |>
        e_legend(bottom = 0, type = "scroll") |>
        e_grid(left = 8, right = 16, top = 16, bottom = 48, containLabel = TRUE)
    }

    ## Metricas do ultimo mes frente ao historico
    driftTable <- reactable(
      lastDrift[c("COLUMN_NAME", "METRIC_NAME", "METRIC_VALUE", "HISTORY_MEDIAN", "LOWER_FENCE",
        "UPPER_FENCE", "DRIFT_STATUS")],
      columns = list(
        COLUMN_NAME = colDef(name = "Coluna", minWidth = 150,
          cell = function(columnName) span(class = "gi-mono", columnName)),
        METRIC_NAME = colDef(name = "Métrica", minWidth = 120),
        METRIC_VALUE = colDef(name = lastMonth, align = "right",
          cell = function(metricValue) FormatDashboardNumber(metricValue, 2L)),
        HISTORY_MEDIAN = colDef(name = "Mediana histórica", align = "right",
          cell = function(metricValue) FormatDashboardNumber(metricValue, 2L)),
        LOWER_FENCE = colDef(name = "Cerca inferior", align = "right",
          cell = function(metricValue) FormatDashboardNumber(metricValue, 2L)),
        UPPER_FENCE = colDef(name = "Cerca superior", align = "right",
          cell = function(metricValue) FormatDashboardNumber(metricValue, 2L)),
        DRIFT_STATUS = colDef(name = "Situação", width = 140, cell = function(driftStatus){
          span(class = paste0("gi-pill is-", statusClasses[[driftStatus]]),
            statusLabels[[driftStatus]])
        })
      ),
      filterable = TRUE,
      highlight = TRUE,
      compact = TRUE,
      defaultPageSize = 12
    )

    tagList(
      div(class = "gi-page-head", h2(tableName), div(class = "gi-meta", sprintf(
        "Faixa de Tukey (Q1 - 1,5 IQR; Q3 + 1,5 IQR) do próprio histórico; %s %d meses ou mais",
        "destaque com", minMonths
      ))),
      tableKpis,
      layout_columns(
      fill = FALSE,
        col_widths = c(6, 6),
        card(card_header("Métricas fora da faixa por coluna e mês"), card_body(heatmapChart)),
        card(card_header("% de nulos ao longo dos meses"), card_body(nullChart))
      ),
      card(card_header(sprintf("Métricas de %s frente ao histórico", lastMonth)),
        card_body(driftTable))
    )
  })
}
####
## Fim
#
