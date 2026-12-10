DetectProfileDrift <- function(profileHistory, pipelineConfig){

  ## Metricas acompanhadas mes a mes, em formato longo
  driftMetrics <- c(
    NULL_PERCENTAGE = "% nulos", AVG_VALUE = "Media", Q50_VALUE = "Mediana",
    STD_VALUE = "Desvio padrao", QTD_DISTINCT = "Distintos", ENTROPY = "Entropia",
    AVG_LENGTH = "Tamanho medio", TRUE_PERCENTAGE = "% verdadeiro"
  )
  profileDrift <- do.call(rbind, lapply(names(driftMetrics), function(metricColumn){
    data.frame(
      TABLE_NAME = profileHistory$TABLE_NAME,
      COLUMN_NAME = profileHistory$COLUMN_NAME,
      DATA_REFERENCIA = profileHistory$DATA_REFERENCIA,
      METRIC_NAME = rep(driftMetrics[[metricColumn]], nrow(profileHistory)),
      METRIC_VALUE = suppressWarnings(as.numeric(profileHistory[[metricColumn]]))
    )
  }))
  profileDrift <- profileDrift[is.finite(profileDrift$METRIC_VALUE), , drop = FALSE]

  ## Faixa de Tukey do proprio historico de cada coluna e metrica
  seriesKey <- paste(
    profileDrift$TABLE_NAME, profileDrift$COLUMN_NAME, profileDrift$METRIC_NAME, sep = "\r"
  )
  metricValue <- profileDrift$METRIC_VALUE
  lowerQuartile <- ave(metricValue, seriesKey, FUN = function(x) quantile(x, 0.25, names = FALSE))
  upperQuartile <- ave(metricValue, seriesKey, FUN = function(x) quantile(x, 0.75, names = FALSE))
  interQuartile <- upperQuartile - lowerQuartile
  profileDrift$MONTH_COUNT <- ave(metricValue, seriesKey, FUN = length)
  profileDrift$HISTORY_MEDIAN <- ave(metricValue, seriesKey, FUN = median)
  profileDrift$LOWER_FENCE <- lowerQuartile - 1.5 * interQuartile
  profileDrift$UPPER_FENCE <- upperQuartile + 1.5 * interQuartile

  ## Fora da faixa so com historico suficiente
  hasHistory <- profileDrift$MONTH_COUNT >= pipelineConfig$report_drift_min_months
  profileDrift$IS_DRIFT <- hasHistory &
    (metricValue < profileDrift$LOWER_FENCE | metricValue > profileDrift$UPPER_FENCE)

  profileDrift[order(profileDrift$TABLE_NAME, profileDrift$COLUMN_NAME, profileDrift$METRIC_NAME,
    profileDrift$DATA_REFERENCIA), , drop = FALSE]
}
####
## Fim
#
