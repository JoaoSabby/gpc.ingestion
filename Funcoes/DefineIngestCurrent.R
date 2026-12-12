DefineIngestCurrent <- function(pipelineConfig, zipFilesTable){

  ## O mes corrente e o mais antigo ainda na entrada; os ZIPs saem so com o mes concluido
  pipelineConfig$first_month_zip <- min(zipFilesTable$DATA_REFERENCIA)

  ## Consecutividade: o mes corrente nao pode pular o mes seguinte ao ultimo carregado
  pipelineConfig$last_month_loaded <- Db("DI_LOAD_MANIFEST", exibirTabela = FALSE) |>
    summarise(
      DATA_REFERENCIA = max(DATA_REFERENCIA, na.rm = TRUE)
    ) |>
    pull(DATA_REFERENCIA) |>
    as_date(tz = "UTC")

  # Se nao possui registros (primeira execucao)
  if(is.na(pipelineConfig$last_month_loaded)){
    # Assume a data do zip mais antigo ser o primero mes carregado
    pipelineConfig$data_referencia <- pipelineConfig$first_month_zip
  } else {
    # Avanca um mes a partir do ultimo mes ja carregado
    pipelineConfig$data_referencia <- pipelineConfig$last_month_loaded + months(1L)
  }

  # Data referencia editada
  pipelineConfig$data_referencia_edit <- as.character(pipelineConfig$data_referencia)

  # Retorna configuracoes com definicao da data corrente
  return(pipelineConfig)
}
####
## Fim
#
