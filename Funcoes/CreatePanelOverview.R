#' @title Montar a Visão geral do Painel Global
#'
#' @usage
#' CreatePanelOverview(ingestManifests)
#'
#' @description
#' Monta a aba Visão geral do Painel Global: indicadores do histórico e quatro gráficos
#' mensais (linhas carregadas, linhas rejeitadas, tabelas por fase e tabelas por modo de
#' carga).
#'
#' @details
#' Linhas e modo de carga contam só a entrega vigente de cada tabela no mês
#' (\code{IS_CURRENT = 1}), para que recargas não somem duas vezes. A fase usa o último
#' manifesto de cada tabela no mês, em qualquer fase, para mostrar o que ficou pelo
#' caminho. Mês sem entrega vigente aparece com zero.
#'
#' Cores: linhas carregadas e APPEND na 1a cor de \code{report_palette}, rejeitadas na
#' 8a, MERGE na 3a; as fases seguem verde (concluída), azul (carregada), amarelo
#' (validada) e cinza (extraída).
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(CreatePanelOverview, code = FALSE), "CreatePanelOverview")`
#'
#' @param ingestManifests \code{tibble} de \code{\link{ReadIngestManifests}}.
#'
#' @return Objeto \code{htmltools} com a aba Visão geral.
#'
#' @seealso \code{\link{PlotPanelMonthLine}}, \code{\link{CreatePanelAccess}}
#'
#' @references
#' DAMA International (2017). DAMA-DMBOK: Data Management Body of Knowledge, 2a ed.,
#' cap. 8 (Data Integration and Interoperability).
#'
#' Apache ECharts: configuration options.
#' \url{https://echarts.apache.org/en/option.html}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' overviewPage <- CreatePanelOverview(ReadIngestManifests())
#' }
#'
#' @export
CreatePanelOverview <- function(ingestManifests){

  ## Separa as entregas usadas nos graficos

  # Paleta dos paineis
  reportPalette <- ConfigGet("report_palette")

  # Entrega vigente de cada tabela no mes
  currentManifests <- ingestManifests |>
    filter(IS_CURRENT == 1L)

  # Ultimo manifesto de cada tabela no mes, em qualquer fase
  lastManifests <- ingestManifests |>
    arrange(desc(ID_DI_INGEST_MANIFEST)) |>
    distinct(TABLE_NAME, DATA_REFERENCIA, .keep_all = TRUE)

  # Meses do historico, em ordem
  monthLevels <- tibble(MONTH = sort(funique(ingestManifests$MONTH)))

  ## Soma as linhas da entrega vigente por mes; mes sem entrega vigente fica com zero
  monthTotals <- currentManifests |>
    group_by(MONTH) |>
    summarise(
      LOADED_ROW_COUNT = sum(LOADED_ROW_COUNT, na.rm = TRUE),
      REJECTED_ROW_COUNT = sum(REJECTED_ROW_COUNT, na.rm = TRUE),
      TOTAL_ROW_COUNT = sum(TOTAL_ROW_COUNT, na.rm = TRUE)
    ) |>
    right_join(monthLevels, by = "MONTH") |>
    mutate(across(-MONTH, function(countValue) fcoalesce(countValue, 0))) |>
    arrange(MONTH)

  ## Monta os indicadores do historico

  # Linhas carregadas, rejeitadas e lidas de todo o historico
  historyLoaded <- sum(monthTotals$LOADED_ROW_COUNT)
  historyRejected <- sum(monthTotals$REJECTED_ROW_COUNT)
  historyRead <- sum(monthTotals$TOTAL_ROW_COUNT)

  # Percentual das linhas lidas que foram rejeitadas
  rejectedPct <- 100 * historyRejected / max(historyRead, 1)

  # Indicadores
  overviewKpis <- div(
    class = "gi-kpis",
    CreateDashboardKpi(
      kpiLabel = "Meses",
      kpiValue = nrow(monthLevels),
      kpiNote = paste(first(monthLevels$MONTH), "a", last(monthLevels$MONTH))
    ),
    CreateDashboardKpi(
      kpiLabel = "Tabelas",
      kpiValue = fnunique(ingestManifests$TABLE_NAME),
      kpiNote = "no histórico"
    ),
    CreateDashboardKpi(
      kpiLabel = "Entregas concluídas",
      kpiValue = nrow(currentManifests),
      kpiNote = "tabela × mês vigentes",
      kpiStatus = "good"
    ),
    CreateDashboardKpi(
      kpiLabel = "Linhas carregadas",
      kpiValue = FormatDashboardNumber(historyLoaded),
      kpiNote = "entrega vigente"
    ),
    CreateDashboardKpi(
      kpiLabel = "Linhas rejeitadas",
      kpiValue = FormatDashboardNumber(historyRejected),
      kpiNote = paste0(FormatDashboardNumber(rejectedPct, 2L), "% das lidas"),
      kpiStatus = "warning"
    )
  )

  ## Desenha as linhas carregadas e rejeitadas por mes

  # Linhas carregadas
  loadedChart <- PlotPanelMonthLine(
    monthTotals = monthTotals,
    valueColumn = "LOADED_ROW_COUNT",
    seriesName = "Linhas carregadas",
    seriesColor = reportPalette[[1L]]
  )

  # Linhas rejeitadas
  rejectedChart <- PlotPanelMonthLine(
    monthTotals = monthTotals,
    valueColumn = "REJECTED_ROW_COUNT",
    seriesName = "Linhas rejeitadas",
    seriesColor = reportPalette[[8L]]
  )

  ## Desenha as tabelas por fase do ultimo manifesto do mes, empilhadas

  # Rotulo e cor de cada fase, na ordem da pilha
  phaseLabels <- c(
    CONCLUDED = "Concluída",
    LOADED = "Carregada",
    VALIDATED = "Validada",
    EXTRACTED = "Extraída"
  )
  phaseColors <- c("#0aac23", "#257de0", "#fbb315", "#8a94a6")

  # Quantidade de tabelas por mes e fase, uma coluna por fase
  phaseTable <- lastManifests |>
    count(MONTH, INGEST_PHASE) |>
    mutate(INGEST_PHASE = phaseLabels[INGEST_PHASE]) |>
    pivot_wider(names_from = INGEST_PHASE, values_from = n, values_fill = 0L) |>
    right_join(monthLevels, by = "MONTH") |>
    arrange(MONTH)

  # Fases presentes no historico
  phaseSeries <- intersect(unname(phaseLabels), names(phaseTable))

  # Barras empilhadas, uma serie por fase
  phaseChart <- reduce(
    .x = phaseSeries,
    .f = function(panelChart, phaseName){
      e_bar_(
        panelChart,
        phaseName,
        stack = "fase",
        barMaxWidth = 46,
        itemStyle = list(borderRadius = 3)
      )
    },
    .init = e_charts_(phaseTable, x = "MONTH")
  ) |>
    e_color(phaseColors[fmatch(phaseSeries, unname(phaseLabels))]) |>
    StylePanelChart()

  ## Desenha as tabelas por modo de carga da entrega vigente, com a linha do total

  # Quantidade de tabelas por mes e modo, uma coluna por modo
  modeTable <- currentManifests |>
    count(MONTH, LOAD_MODE) |>
    pivot_wider(names_from = LOAD_MODE, values_from = n, values_fill = 0L) |>
    right_join(monthLevels, by = "MONTH") |>
    mutate(across(-MONTH, function(countValue) fcoalesce(countValue, 0L))) |>
    arrange(MONTH)

  # Modos presentes no historico
  modeSeries <- intersect(c("APPEND", "MERGE"), names(modeTable))

  # Total de tabelas do mes
  modeTable$Total <- rowSums(select(modeTable, all_of(modeSeries)))

  # Barras por modo e linha tracejada do total
  modeChart <- reduce(
    .x = modeSeries,
    .f = function(panelChart, modeName){
      e_bar_(
        panelChart,
        modeName,
        barMaxWidth = 34,
        itemStyle = list(borderRadius = 4)
      )
    },
    .init = e_charts_(modeTable, x = "MONTH")
  ) |>
    e_line_(
      "Total",
      smooth = FALSE,
      symbolSize = 9,
      lineStyle = list(width = 3, type = "dashed"),
      label = list(show = TRUE, position = "top", color = "#191919", fontWeight = 600)
    ) |>
    e_color(c(reportPalette[c(1L, 3L)][seq_along(modeSeries)], "#0e3d7e")) |>
    StylePanelChart()

  ## Monta a aba com cabecalho, indicadores, os quatro graficos e o rodape
  overviewPage <- div(
    class = "gi-page",
    div(
      class = "gi-page-head",
      h2("Evolução da ingestão"),
      div(class = "gi-meta", "DI_INGEST_MANIFEST · entrega vigente de cada tabela no mês")
    ),
    overviewKpis,
    layout_columns(
      fill = FALSE,
      col_widths = c(6L, 6L),
      card(card_header("Linhas carregadas por mês"), card_body(loadedChart)),
      card(card_header("Linhas rejeitadas por mês"), card_body(rejectedChart))
    ),
    layout_columns(
      fill = FALSE,
      col_widths = c(6L, 6L),
      card(
        card_header("Tabelas por fase", span(class = "gi-card-note", "último manifesto do mês")),
        card_body(phaseChart)
      ),
      card(
        card_header(
          "Tabelas por modo de carga",
          span(class = "gi-card-note", "APPEND, MERGE e total")
        ),
        card_body(modeChart)
      )
    ),
    div(
      class = "gi-footer",
      paste0(
        "Gerado em ", FormatDashboardTime(Sys.time()),
        " a partir de DI_INGEST_MANIFEST, DI_INGEST_RUN e DI_INGEST_MAPPING"
      )
    )
  )

  # Retorna a aba Visao geral
  return(overviewPage)
}
####
## Fim
#
