#' @title Aplicar a aparência comum aos gráficos dos painéis
#'
#' @usage
#' StylePanelChart(panelChart)
#'
#' @description
#' Aplica a um gráfico \code{echarts4r} a aparência comum do Painel Global: margens,
#' dica por eixo, legenda no topo, grade discreta e números no padrão brasileiro.
#'
#' @details
#' Os rótulos do eixo vertical usam \code{toLocaleString('pt-BR')} no navegador, de modo
#' que o separador de milhar é o ponto. A fonte é a IBM Plex Sans embutida no painel.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(StylePanelChart, code = FALSE), "StylePanelChart")`
#'
#' @param panelChart Gráfico \code{echarts4r} já com as séries.
#'
#' @return Gráfico \code{echarts4r} com a aparência aplicada.
#'
#' @seealso \code{\link{PlotPanelMonthLine}}, \code{\link{CreatePanelOverview}}
#'
#' @references
#' Apache ECharts: configuration options.
#' \url{https://echarts.apache.org/en/option.html}
#'
#' Coene, J. echarts4r: Create Interactive Graphs with Echarts JavaScript.
#' \url{https://echarts4r.john-coene.com/}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' panelChart <- StylePanelChart(panelChart)
#' }
#'
#' @export
StylePanelChart <- function(panelChart){

  ## Aplica margens, dica por eixo, legenda, eixos discretos e numeros no padrao brasileiro
  panelChart <- panelChart |>
    e_grid(left = 56, right = 24, top = 48, bottom = 40) |>
    e_tooltip(
      trigger = "axis",
      backgroundColor = "rgba(25, 25, 25, .88)",
      borderWidth = 0,
      textStyle = list(color = "#fff")
    ) |>
    e_legend(top = 4, itemWidth = 14, itemHeight = 8) |>
    e_x_axis(
      axisTick = list(show = FALSE),
      axisLine = list(lineStyle = list(color = "#c9ced6"))
    ) |>
    e_y_axis(
      splitLine = list(lineStyle = list(type = "dashed", color = "#e7e7e7")),
      axisLabel = list(formatter = JS("function (v) { return v.toLocaleString('pt-BR'); }"))
    ) |>
    e_text_style(fontFamily = "IBM Plex Sans")

  # Retorna o grafico com a aparencia comum
  return(panelChart)
}
####
## Fim
#
