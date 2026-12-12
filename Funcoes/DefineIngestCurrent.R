DefineIngestCurrent <- function(zipFilesTable){

  ## O mes corrente e o mais antigo ainda na entrada; os ZIPs saem so com o mes concluido
  dataReferencia <- min(zipFilesTable$DATA_REFERENCIA)

  ## Consecutividade: o mes corrente nao pode pular o mes seguinte ao ultimo carregado
  lastMonthLoaded <- Db("DI_INGEST_MANIFEST", exibirTabela = FALSE) |>
    summarise(
      DATA_REFERENCIA = max(DATA_REFERENCIA, na.rm = TRUE)
    ) |>
    pull(DATA_REFERENCIA) |>
    as_date(tz = "UTC")

  # Mes seguinte ao ultimo carregado; sem registros (primeira execucao), o proprio mes corrente
  nextMonth <- dataReferencia
  if(!is.na(lastMonthLoaded)){
    nextMonth <- lastMonthLoaded + months(1L)
  }

  # Interrompe quando o mes corrente pula o mes seguinte ao ultimo carregado
  if(dataReferencia > nextMonth){
    cli_abort("O mês {dataReferencia} da entrada pula o mês {nextMonth}, ainda não carregado.")
  }

  ## Grava a data corrente no armazenamento da configuracao

  # Data referencia
  ConfigSet(
    configKey   = "data_referencia",
    configValue = dataReferencia
  )

  # Data referencia editada
  ConfigSet(
    configKey   = "data_referencia_edit",
    configValue = as.character(dataReferencia)
  )

  # Retorna TRUE: data corrente gravada
  return(invisible(TRUE))
}
####
## Fim
#
