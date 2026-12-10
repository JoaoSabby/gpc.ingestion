CreateDashboardReconciliation <- function(loadEvents, tableNames, pipelineConfig){

  ## Checagens de cada evento; R1 e R4 interrompem o pipeline, entao valem com o manifesto
  hasManifest <- !is.na(loadEvents$ID_DI_LOAD_MANIFEST)
  loadEvents$CHECK_R1 <- ifelse(hasManifest, "OK", "PENDING")
  loadEvents$CHECK_R2 <- ifelse(!hasManifest, "PENDING", ifelse(
    loadEvents$TOTAL_ROW_COUNT == loadEvents$VALID_ROW_COUNT + loadEvents$REJECTED_ROW_COUNT,
    "OK", "FAIL"
  ))
  loadEvents$CHECK_R3 <- ifelse(!hasManifest, "PENDING", ifelse(
    loadEvents$LOADED_ROW_COUNT == loadEvents$VALID_ROW_COUNT, "OK", "FAIL"
  ))
  loadEvents$CHECK_R4 <- loadEvents$CHECK_R1
  loadEvents$MONTH <- substr(loadEvents$DATA_REFERENCIA, 1, 7)
  loadEvents$REJECTED_PCT <- 100 * loadEvents$REJECTED_ROW_COUNT / loadEvents$TOTAL_ROW_COUNT
  checkSymbols <- c(OK = "✓", FAIL = "✗", PENDING = "—")
  checkClasses <- c(OK = "good", FAIL = "critical", PENDING = "neutral")
  checkTitles <- c(
    CHECK_R1 = "R1: linhas lidas consecutivas, de 1 à última",
    CHECK_R2 = "R2: lidas = válidas + rejeitadas",
    CHECK_R3 = "R3: válidas = linhas na partição",
    CHECK_R4 = "R4: o segmento do lote pertence à tabela final"
  )

  CreateDashboardTablePanels(tableNames, function(tableName){
    tableEvents <- loadEvents[loadEvents$TABLE_NAME == tableName, , drop = FALSE]
    isCurrent <- tableEvents$IS_CURRENT == 1 & !is.na(tableEvents$ID_DI_LOAD_MANIFEST)
    currentEvents <- tableEvents[isCurrent, , drop = FALSE]
    currentEvents <- currentEvents[order(currentEvents$MONTH), , drop = FALSE]
    checkColumns <- names(checkTitles)
    failedChecks <- sum(as.matrix(tableEvents[checkColumns]) == "FAIL")

    ## Indicadores da tabela
    tableKpis <- div(
      class = "gi-kpis",
      CreateDashboardKpi("Meses reconciliados", nrow(currentEvents), kpiStatus = "good"),
      CreateDashboardKpi("Checagens com falha", failedChecks, "R1 a R4",
        if(failedChecks > 0) "critical" else "good"),
      CreateDashboardKpi("Linhas no último mês", FormatDashboardNumber(
        tail(currentEvents$LOADED_ROW_COUNT, 1)
      ), tail(currentEvents$MONTH, 1), "neutral"),
      CreateDashboardKpi("Média mensal",
        FormatDashboardNumber(mean(currentEvents$LOADED_ROW_COUNT)), "linhas carregadas",
        "neutral")
    )
    if(nrow(currentEvents) == 0L){
      return(tagList(div(class = "gi-page-head", h2(tableName)), tableKpis))
    }

    ## Volume por mes: validas e rejeitadas
    volumeChart <- currentEvents |>
      e_charts(MONTH, height = "300px", width = "100%") |>
      e_bar(VALID_ROW_COUNT, name = "Válidas (carregadas)", stack = "linhas") |>
      e_bar(REJECTED_ROW_COUNT, name = "Rejeitadas", stack = "linhas",
        itemStyle = list(borderRadius = c(4, 4, 0, 0))) |>
      e_color(pipelineConfig$report_palette[c(1, 8)]) |>
      e_tooltip(trigger = "axis") |>
      e_legend(bottom = 0) |>
      e_grid(left = 8, right = 16, top = 16, bottom = 40, containLabel = TRUE)

    ## Percentual rejeitado por mes
    rejectedChart <- currentEvents |>
      e_charts(MONTH, height = "300px", width = "100%") |>
      e_line(REJECTED_PCT, name = "% rejeitadas", symbolSize = 8, lineStyle = list(width = 2),
        areaStyle = list(opacity = 0.08)) |>
      e_color(pipelineConfig$report_palette[8]) |>
      e_tooltip(trigger = "axis") |>
      e_legend(show = FALSE) |>
      e_grid(left = 8, right = 16, top = 16, bottom = 24, containLabel = TRUE)

    ## Checagens de cada evento
    checkDefs <- lapply(checkColumns, function(checkColumn){
      colDef(name = sub(":.*", "", checkTitles[[checkColumn]]), width = 60, align = "center",
        header = function(columnName) span(title = checkTitles[[checkColumn]], columnName),
        cell = function(checkValue){
          span(class = paste0("gi-check is-", checkClasses[[checkValue]]),
            title = checkTitles[[checkColumn]], checkSymbols[[checkValue]])
        })
    })
    tableEvents <- tableEvents[order(tableEvents$CREATED_AT, decreasing = TRUE), , drop = FALSE]
    checkTable <- reactable(
      tableEvents[c("MONTH", "CREATED_AT", "TOTAL_ROW_COUNT", "VALID_ROW_COUNT",
        "REJECTED_ROW_COUNT", "LOADED_ROW_COUNT", checkColumns)],
      columns = c(
        list(
          MONTH = colDef(name = "Mês", width = 85),
          CREATED_AT = colDef(name = "Evento", width = 160),
          TOTAL_ROW_COUNT = colDef(name = "Lidas", align = "right",
            cell = function(rowCount) FormatDashboardNumber(rowCount)),
          VALID_ROW_COUNT = colDef(name = "Válidas", align = "right",
            cell = function(rowCount) FormatDashboardNumber(rowCount)),
          REJECTED_ROW_COUNT = colDef(name = "Rejeitadas", align = "right",
            cell = function(rowCount) FormatDashboardNumber(rowCount)),
          LOADED_ROW_COUNT = colDef(name = "Na partição", align = "right",
            cell = function(rowCount) FormatDashboardNumber(rowCount))
        ),
        setNames(checkDefs, checkColumns)
      ),
      highlight = TRUE,
      compact = TRUE,
      defaultPageSize = 12
    )

    tagList(
      div(class = "gi-page-head", h2(tableName),
        div(class = "gi-meta", "Versão vigente de cada mês; checagens de todos os eventos")),
      tableKpis,
      layout_columns(
      fill = FALSE,
        col_widths = c(7, 5),
        card(card_header("Linhas por mês"), card_body(volumeChart)),
        card(card_header("% de linhas rejeitadas por mês"), card_body(rejectedChart))
      ),
      card(card_header("Reconciliação de cada evento", span(class = "gi-card-note", paste(
        "R1 e R4 interrompem o pipeline; R2 e R3 também são CHECK do DI_LOAD_MANIFEST.",
        "Passe o mouse sobre a coluna para ver a regra"
      ))), card_body(checkTable))
    )
  })
}
####
## Fim
#
