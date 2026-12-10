DefineCurrentReferenceDate <- function(pipelineConfig){

  ## ZIPs presentes na entrada e a data de cada um
  zipNames <- list.files(pipelineConfig$path_input, pattern = pipelineConfig$zip_name_regex)
  if(length(zipNames) == 0L){
    cli_abort("Nenhum ZIP na entrada {.path {pipelineConfig$path_input}}.", call = caller_env())
  }
  zipDates <- as.Date(sub(pipelineConfig$zip_name_regex, "\\2", zipNames), "%Y%m%d")

  ## O mes corrente e o mais antigo ainda na entrada; os ZIPs saem so com o mes concluido
  dataReferencia <- min(zipDates)

  ## Consecutividade: o mes corrente nao pode pular o mes seguinte ao ultimo carregado
  lastMonth <- as.Date(DuckdbOracleQuery(
    TemplateRead(fileTemplate = "oracle_select_DI_LOAD_MANIFEST_LAST_MONTH.sql")
  )$DATA_REFERENCIA)
  hasLastMonth <- length(lastMonth) == 1L && !is.na(lastMonth)
  nextMonth <- dataReferencia
  if(hasLastMonth){
    nextMonth <- seq(lastMonth, by = "month", length.out = 2L)[2L]
  }
  if(dataReferencia > nextMonth){
    cli_abort(c(
      "O mes {format(dataReferencia, '%Y-%m')} pula o mes {format(nextMonth, '%Y-%m')}.",
      "i" = "Ultimo mes carregado: {format(lastMonth, '%Y-%m')}."
    ), call = caller_env())
  }

  dataReferencia
}
####
## Fim
#
