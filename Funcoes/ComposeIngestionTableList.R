ComposeIngestionTableList <- function(pipelineConfig, zipFilesTable){

  ## Tabelas qualificadas no mapeamento
  ingestionTableList <- Db("DI_LOAD_MAPPING", exibirTabela = FALSE) |>
    filter(
      LIFECYCLE_STAGE == "QUALIFIED"
    ) |>
    select(BATCH_NUM, TABLE_CODE, TABLE_NAME, LOAD_MODE) |>
    arrange(BATCH_NUM, TABLE_CODE) |>
    collect()

  # Se a tabela de mapeamento esta em branco deve abortar
  if(nrow(ingestionTableList) == 0L){
    cli_abort("Nenhuma tabela qualificada em {.val DI_LOAD_MAPPING}.")
  }

  # Incorpora zip de importacaoo
  ingestionTableList %<>%
    inner_join(
      zipFilesTable |>
        filter(
          DATA_REFERENCIA == pipelineConfig$data_referencia
        ),
      by = "BATCH_NUM"
    ) |>
    select(DATA_REFERENCIA, everything())


  # Retorna a configuracao do pipeline com a lista de tabelas
  return(ingestionTableList)
}
####
## Fim
#
