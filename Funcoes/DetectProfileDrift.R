DetectProfileDrift <- function(profileHistory, pipelineConfig){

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
      IS_DRIFT = MONTH_COUNT >= pipelineConfig$report_drift_min_months &
        (METRIC_VALUE < LOWER_FENCE | METRIC_VALUE > UPPER_FENCE)
    ) |>
    arrange(TABLE_NAME, COLUMN_NAME, METRIC_NAME, DATA_REFERENCIA)

  # Retorna a serie de cada metrica com a faixa e a marca de drift
  return(profileDrift)
}
####
## Fim
#
