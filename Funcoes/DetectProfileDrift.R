#' @title Detectar drift no perfil das colunas
#'
#' @usage
#' DetectProfileDrift(profileHistory)
#'
#' @description
#' Marca, para cada tabela, coluna e métrica do perfil, os meses cujo valor sai da faixa
#' de Tukey calculada sobre o próprio histórico.
#'
#' @details
#' As métricas acompanhadas são percentual de nulos, média, mediana, desvio padrão,
#' distintos, entropia, tamanho médio e percentual de verdadeiro. O histórico é posto
#' em formato longo, sem valores não finitos.
#'
#' Para cada série, com quartis \eqn{Q_1} e \eqn{Q_3} e \eqn{IQR = Q_3 - Q_1}:
#' \deqn{[Q_1 - 1{,}5\,IQR,\; Q_3 + 1{,}5\,IQR]}
#' Um mês tem drift quando o valor sai dessa faixa e a série tem ao menos
#' `ConfigGet("report_drift_min_months")` meses.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(DetectProfileDrift, code = FALSE), "DetectProfileDrift")`
#'
#' @param profileHistory `tibble` do histórico de perfil
#'   (`BDQ.DQ_PROFILE_COLUMN`), com `TABLE_NAME`, `COLUMN_NAME`, `DATA_REFERENCIA` e as
#'   colunas das métricas.
#'
#' @return `tibble` com uma linha por tabela, coluna, mês e métrica: `METRIC_NAME`,
#'   `METRIC_VALUE`, `MONTH_COUNT`, `HISTORY_MEDIAN`, `LOWER_FENCE`, `UPPER_FENCE` e
#'   `IS_DRIFT`.
#'
#' @seealso \code{\link{CreateDashboardDrift}}, \code{\link{ReadIngestionHistory}}
#'
#' @references
#' Tukey, J. W. (1977). Exploratory Data Analysis. Addison-Wesley.
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' profileDrift <- DetectProfileDrift(profileHistory)
#' }
#'
#' @export
DetectProfileDrift <- function(profileHistory){

  ## Monta as metricas acompanhadas mes a mes, em formato longo

  # Coluna do perfil e nome exibido de cada metrica
  driftMetrics <- tibble(
    METRIC_COLUMN = c(
      "NULL_PERCENTAGE",
      "AVG_VALUE",
      "Q50_VALUE",
      "STD_VALUE",
      "QTD_DISTINCT",
      "ENTROPY",
      "AVG_LENGTH",
      "TRUE_PERCENTAGE"
    ),
    METRIC_NAME = c(
      "% nulos",
      "Media",
      "Mediana",
      "Desvio padrao",
      "Distintos",
      "Entropia",
      "Tamanho medio",
      "% verdadeiro"
    )
  )

  # Uma linha por coluna, mes e metrica; metrica ausente na coluna fica de fora
  profileDrift <- profileHistory |>
    select(TABLE_NAME, COLUMN_NAME, DATA_REFERENCIA, all_of(driftMetrics$METRIC_COLUMN)) |>
    mutate(across(all_of(driftMetrics$METRIC_COLUMN), as.numeric)) |>
    pivot_longer(
      cols      = all_of(driftMetrics$METRIC_COLUMN),
      names_to  = "METRIC_COLUMN",
      values_to = "METRIC_VALUE"
    ) |>
    filter(is.finite(METRIC_VALUE)) |>
    inner_join(
      y  = driftMetrics,
      by = "METRIC_COLUMN"
    ) |>
    select(-METRIC_COLUMN)

  ## Calcula a faixa de Tukey do proprio historico de cada coluna e metrica
  profileDrift <- profileDrift |>
    group_by(TABLE_NAME, COLUMN_NAME, METRIC_NAME) |>
    mutate(
      MONTH_COUNT    = n(),
      HISTORY_MEDIAN = median(METRIC_VALUE),
      LOWER_QUARTILE = quantile(METRIC_VALUE, 0.25, names = FALSE),
      UPPER_QUARTILE = quantile(METRIC_VALUE, 0.75, names = FALSE)
    ) |>
    ungroup() |>
    mutate(
      LOWER_FENCE = LOWER_QUARTILE - 1.5 * (UPPER_QUARTILE - LOWER_QUARTILE),
      UPPER_FENCE = UPPER_QUARTILE + 1.5 * (UPPER_QUARTILE - LOWER_QUARTILE)
    ) |>
    select(-LOWER_QUARTILE, -UPPER_QUARTILE)

  ## Marca o drift: fora da faixa e com historico suficiente
  profileDrift <- profileDrift |>
    mutate(
      IS_DRIFT = MONTH_COUNT >= ConfigGet("report_drift_min_months") &
        (METRIC_VALUE < LOWER_FENCE | METRIC_VALUE > UPPER_FENCE)
    ) |>
    arrange(TABLE_NAME, COLUMN_NAME, METRIC_NAME, DATA_REFERENCIA)

  # Retorna a serie de cada metrica com a faixa e a marca de drift
  return(profileDrift)
}
####
## Fim
#
