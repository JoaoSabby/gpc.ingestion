DefineIngestCurrent <- function(zipFilesTable){

  ## O mes corrente e o mais antigo ainda na entrada; os ZIPs saem so com o mes concluido
  firstMonthZip <- min(zipFilesTable$DATA_REFERENCIA)

  ## Consecutividade: o mes corrente nao pode pular o mes seguinte ao ultimo carregado
  lastMonthLoaded <- Db("DI_LOAD_MANIFEST", exibirTabela = FALSE) |>
    summarise(
      DATA_REFERENCIA = max(DATA_REFERENCIA, na.rm = TRUE)
    ) |>
    pull(DATA_REFERENCIA) |>
    as_date(tz = "UTC")

  # Se nao possui registros (primeira execucao)
  if(is.na(lastMonthLoaded)){
    # Assume a data do zip mais antigo ser o primero mes carregado
    dataReferencia <- firstMonthZip
  } else {
    # Avanca um mes a partir do ultimo mes ja carregado
    dataReferencia <- lastMonthLoaded + months(1L)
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
