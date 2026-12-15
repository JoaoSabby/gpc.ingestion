#' @title Desenhar a linha mensal de uma contagem do Painel Global
#'
#' @usage
#' PlotPanelMonthLine(monthTotals, valueColumn, seriesName, seriesColor)
#'
#' @description
#' Desenha uma série mensal em linha suave com área, rótulo em cada ponto e a aparência
#' comum dos painéis.
#'
#' @details
#' O eixo horizontal é a coluna \code{MONTH} de \code{monthTotals}. A suavização é
#' monotônica no eixo horizontal, para a curva não inventar picos entre os meses. Os
#' rótulos usam o separador de milhar brasileiro.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(PlotPanelMonthLine, code = FALSE), "PlotPanelMonthLine")`
#'
#' @param monthTotals \code{tibble} com uma linha por mês e a coluna \code{MONTH}.
#' @param valueColumn Nome da coluna de \code{monthTotals} desenhada.
#' @param seriesName Nome da série, exibido na dica.
#' @param seriesColor Cor da série, em hexadecimal.
#'
#' @return Gráfico \code{echarts4r} da série mensal.
#'
#' @seealso \code{\link{StylePanelChart}}, \code{\link{CreatePanelOverview}}
#'
#' @references
#' Apache ECharts: series-line.
#' \url{https://echarts.apache.org/en/option.html#series-line}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' loadedChart <- PlotPanelMonthLine(
#'   monthTotals = monthTotals,
#'   valueColumn = "LOADED_ROW_COUNT",
#'   seriesName = "Linhas carregadas",
#'   seriesColor = "#257de0"
#' )
#' }
#'
#' @export
PlotPanelMonthLine <- function(monthTotals, valueColumn, seriesName, seriesColor){

  ## Desenha a serie mensal em linha suave, com area e rotulo em cada ponto
  monthChart <- monthTotals |>
    e_charts_(x = "MONTH") |>
    e_line_(
      valueColumn,
      name = seriesName,
      smooth = .3,
      smoothMonotone = "x",
      symbolSize = 9,
      lineStyle = list(width = 3),
      areaStyle = list(opacity = .12),
      label = list(
        show = TRUE,
        position = "top",
        color = "#666",
        formatter = JS("function (p) { return Number(p.value[1]).toLocaleString('pt-BR'); }")
      )
    ) |>
    e_color(seriesColor) |>
    StylePanelChart() |>
    e_legend(show = FALSE)

  # Retorna o grafico da serie mensal
  return(monthChart)
}
####
## Fim
#
