#' @title Montar a aba de drift do painel
#'
#' @usage
#' CreateDashboardDrift(profileDrift, tableNames)
#'
#' @description
#' Monta a aba do painel que mostra, por tabela e coluna, as métricas do perfil de cada
#' mês frente à faixa de Tukey do próprio histórico.
#'
#' @details
#' Cada métrica no mês é classificada como dentro ou fora da faixa calculada por
#' \code{\link{DetectProfileDrift}}. Tabela sem perfil mostra um painel informativo.
#'
#' O painel é de acompanhamento e é gerado pela \code{\link{IngestCurrent}} quando
#' \code{resultPanel = TRUE}.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(CreateDashboardDrift, code = FALSE), "CreateDashboardDrift")`
#'
#' @param profileDrift \code{tibble} devolvido por \code{\link{DetectProfileDrift}}.
#' @param tableNames Vetor de caracteres com os nomes das tabelas, na ordem do seletor.
#'
#' @return Objeto \code{htmltools} com o conteúdo da aba.
#'
#' @seealso \code{\link{DetectProfileDrift}}, \code{\link{CreateIngestionDashboard}}
#'
#' @references
#' Tukey, J. W. (1977). Exploratory Data Analysis. Addison-Wesley.
#'
#' Posit. bslib: Custom Bootstrap Sass themes for shiny and rmarkdown.
#' \url{https://rstudio.github.io/bslib/}
#'
#' Lin, G. reactable: Interactive Data Tables for R.
#' \url{https://glin.github.io/reactable/}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' driftTab <- CreateDashboardDrift(profileDrift = profileDrift, tableNames = tableNames)
#' }
#'
#' @export
CreateDashboardDrift <- function(profileDrift, tableNames){

  ## Classifica cada metrica no mes frente a faixa de Tukey do historico

  # Meses exigidos para destacar o drift
  minMonths <- ConfigGet("report_drift_min_months")

  # Situacao: historico curto, fora ou dentro da faixa
  profileDrift <- profileDrift |>
    mutate(
      MONTH = str_sub(DATA_REFERENCIA, 1L, 7L),
      DRIFT_STATUS = fcase(
        MONTH_COUNT < minMonths, "SHORT",
        IS_DRIFT, "OUT",
        default = "IN"
      )
    )

  # Rotulo e classe de cada situacao
  statusLabels <- c(OUT = "Fora da faixa", IN = "Dentro da faixa", SHORT = "Histórico curto")

  # Classe de cada situacao
  statusClasses <- c(OUT = "critical", IN = "good", SHORT = "neutral")

  ## Monta um bloco por tabela
  driftTab <- CreateDashboardTablePanels(
    tableNames = tableNames,
    createTablePanel = function(tableName){

      # Series da tabela
      tableDrift <- profileDrift |>
        filter(TABLE_NAME == tableName)

      # Sem perfil, so a mensagem
      if(nrow(tableDrift) == 0L){

        # Monta o cabecalho com a mensagem de tabela sem perfil
        emptyPanel <- tagList(
          div(class = "gi-page-head", h2(tableName)),
          card(card_body(div(class = "gi-empty", "Sem perfil para acompanhar o drift.")))
        )

        # Retorna o painel sem perfil
        return(emptyPanel)
      }

      ## Calcula os indicadores do ultimo mes

      # Meses do historico e o ultimo deles
      driftMonths <- sort(unique(tableDrift$MONTH))

      # Ultimo mes do historico
      lastMonth <- last(driftMonths)

      # Metricas do ultimo mes, as fora da faixa primeiro
      lastDrift <- tableDrift |>
        filter(MONTH == lastMonth) |>
        arrange(match(DRIFT_STATUS, c("OUT", "IN", "SHORT")))

      # Metricas fora da faixa no ultimo mes
      lastOutCount <- sum(lastDrift$DRIFT_STATUS == "OUT")

      # Cor do historico: bom quando ja basta para o destaque
      historyStatus <- "neutral"

      # Historico suficiente deixa a cor boa
      if(length(driftMonths) >= minMonths){
        historyStatus <- "good"
      }

      # Cor das metricas fora da faixa: critica quando houver alguma
      outStatus <- "good"

      # Com metrica fora da faixa, a cor vira critica
      if(lastOutCount > 0L){
        outStatus <- "critical"
      }

      # Indicadores
      tableKpis <- div(
        class = "gi-kpis",
        CreateDashboardKpi(
          kpiLabel  = "Meses no histórico",
          kpiValue  = length(driftMonths),
          kpiNote   = paste("destaque a partir de", minMonths),
          kpiStatus = historyStatus
        ),
        CreateDashboardKpi(
          kpiLabel  = "Métricas fora da faixa",
          kpiValue  = lastOutCount,
          kpiNote   = lastMonth,
          kpiStatus = outStatus
        ),
        CreateDashboardKpi(
          kpiLabel  = "Colunas com drift",
          kpiValue  = n_distinct(lastDrift$COLUMN_NAME[lastDrift$DRIFT_STATUS == "OUT"]),
          kpiNote   = lastMonth,
          kpiStatus = "neutral"
        ),
        CreateDashboardKpi(
          kpiLabel  = "Meses com drift",
          kpiValue  = n_distinct(tableDrift$MONTH[tableDrift$DRIFT_STATUS == "OUT"]),
          kpiNote   = "em todo o histórico",
          kpiStatus = "neutral"
        )
      )

      ## Monta o mapa de calor: metricas fora da faixa por coluna e mes

      # Metricas fora da faixa por coluna e mes; -1 marca historico curto
      driftCells <- tableDrift |>
        group_by(COLUMN_NAME, MONTH) |>
        summarise(
          DRIFT_COUNT = sum(DRIFT_STATUS == "OUT"),
          HAS_HISTORY = any(DRIFT_STATUS != "SHORT"),
          .groups = "drop"
        ) |>
        mutate(DRIFT_COUNT = fifelse(HAS_HISTORY, DRIFT_COUNT, -1L))

      # Altura proporcional a quantidade de colunas
      chartHeight <- paste0(max(240, 24 * n_distinct(driftCells$COLUMN_NAME) + 90), "px")

      # Faixas de cor do mapa
      heatmapPieces <- list(
        list(value = -1, label = "histórico curto", color = "#eceff3"),
        list(value = 0, label = "nenhuma", color = "#e3f6e6"),
        list(min = 1, max = 1, label = "1 métrica", color = "#f18a59"),
        list(min = 2, label = "2 ou mais", color = "#dc3c3d")
      )

      # Mapa de calor
      heatmapChart <- driftCells |>
        e_charts(MONTH, height = chartHeight, width = "100%") |>
        e_heatmap(
          COLUMN_NAME,
          DRIFT_COUNT,
          itemStyle = list(borderColor = "#ffffff", borderWidth = 2, borderRadius = 3)
        ) |>
        e_visual_map(
          DRIFT_COUNT,
          type = "piecewise",
          orient = "horizontal",
          left = "center",
          bottom = 0,
          pieces = heatmapPieces
        ) |>
        e_tooltip() |>
        e_grid(left = 8, right = 16, top = 8, bottom = 64, containLabel = TRUE)

      ## Monta a evolucao do percentual de nulos das colunas que tem nulos, ate oito series

      # Percentual de nulos por coluna e mes
      nullDrift <- tableDrift |>
        filter(METRIC_NAME == "% nulos")

      # Colunas com nulos, da maior para a menor taxa maxima
      nullColumns <- nullDrift |>
        group_by(COLUMN_NAME) |>
        summarise(MAX_VALUE = max(METRIC_VALUE), .groups = "drop") |>
        filter(MAX_VALUE > 0) |>
        arrange(desc(MAX_VALUE)) |>
        slice_head(n = 8L) |>
        pull(COLUMN_NAME)

      # Sem coluna com nulos, mensagem no lugar do grafico
      nullChart <- div(class = "gi-empty", "Nenhuma coluna com nulos no período.")

      # Uma linha por coluna com nulos
      if(length(nullColumns) > 0L){

        # Uma linha por mes e uma coluna por coluna da tabela
        nullWide <- nullDrift |>
          filter(COLUMN_NAME %in% nullColumns) |>
          select(MONTH, COLUMN_NAME, METRIC_VALUE) |>
          pivot_wider(names_from = COLUMN_NAME, values_from = METRIC_VALUE) |>
          select(MONTH, all_of(nullColumns)) |>
          arrange(MONTH)

        # Grafico de linhas
        nullChart <- reduce(
          .x = nullColumns,
          .f = function(lineChart, columnName){
            e_line_(lineChart, columnName, symbolSize = 8, lineStyle = list(width = 2))
          },
          .init = e_charts(nullWide, MONTH, height = "300px", width = "100%")
        ) |>
          e_color(ConfigGet("report_palette")[seq_along(nullColumns)]) |>
          e_tooltip(trigger = "axis") |>
          e_legend(bottom = 0, type = "scroll") |>
          e_grid(left = 8, right = 16, top = 16, bottom = 48, containLabel = TRUE)
      }

      ## Monta a tabela das metricas do ultimo mes frente ao historico

      # Celula de metrica com duas casas
      metricCell <- function(metricValue){
        FormatDashboardNumber(
          numberValue   = metricValue,
          decimalDigits = 2L
        )
      }

      # Tabela das metricas
      driftTable <- reactable(
        data = lastDrift |>
          select(
            COLUMN_NAME, METRIC_NAME, METRIC_VALUE, HISTORY_MEDIAN, LOWER_FENCE, UPPER_FENCE,
            DRIFT_STATUS
          ),
        columns = list(
          COLUMN_NAME = colDef(
            name = "Coluna",
            minWidth = 150,
            cell = function(columnName) span(class = "gi-mono", columnName)
          ),
          METRIC_NAME = colDef(name = "Métrica", minWidth = 120),
          METRIC_VALUE = colDef(name = lastMonth, align = "right", cell = metricCell),
          HISTORY_MEDIAN = colDef(name = "Mediana histórica", align = "right", cell = metricCell),
          LOWER_FENCE = colDef(name = "Cerca inferior", align = "right", cell = metricCell),
          UPPER_FENCE = colDef(name = "Cerca superior", align = "right", cell = metricCell),
          DRIFT_STATUS = colDef(
            name = "Situação",
            width = 140,
            cell = function(driftStatus){
              span(
                class = paste0("gi-pill is-", statusClasses[[driftStatus]]),
                statusLabels[[driftStatus]]
              )
            }
          )
        ),
        filterable = TRUE,
        highlight = TRUE,
        compact = TRUE,
        defaultPageSize = 12
      )

      # Nota do metodo
      driftNote <- paste0(
        "Faixa de Tukey (Q1 - 1,5 IQR; Q3 + 1,5 IQR) do próprio histórico; destaque com ",
        minMonths,
        " meses ou mais"
      )

      # Monta cabecalho, indicadores, graficos e tabela da tabela
      tablePanel <- tagList(
        div(class = "gi-page-head", h2(tableName), div(class = "gi-meta", driftNote)),
        tableKpis,
        layout_columns(
          fill = FALSE,
          col_widths = c(6, 6),
          card(card_header("Métricas fora da faixa por coluna e mês"), card_body(heatmapChart)),
          card(card_header("% de nulos ao longo dos meses"), card_body(nullChart))
        ),
        card(
          card_header(paste("Métricas de", lastMonth, "frente ao histórico")),
          card_body(driftTable)
        )
      )

      # Retorna o painel da tabela
      return(tablePanel)
    }
  )

  # Retorna a aba de drift
  return(driftTab)
}
####
## Fim
#
