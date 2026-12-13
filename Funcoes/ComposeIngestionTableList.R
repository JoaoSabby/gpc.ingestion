ComposeIngestionTableList <- function(zipFilesTable){

  ## Tabelas qualificadas no mapeamento
  ingestionTableList <- Db("DI_INGEST_MAPPING", exibirTabela = FALSE) |>
    filter(
      LIFECYCLE_STAGE == "QUALIFIED"
    ) |>
    select(BATCH_NUM, TABLE_CODE, TABLE_NAME, LOAD_MODE) |>
    arrange(BATCH_NUM, TABLE_CODE) |>
    collect()

  # Se a tabela de mapeamento esta em branco deve abortar
  if(nrow(ingestionTableList) == 0L){
    cli_abort("Nenhuma tabela qualificada em {.val DI_INGEST_MAPPING}.")
  }

  # Incorpora zip de importacaoo
  ingestionTableList %<>%
    inner_join(
      zipFilesTable |>
        filter(
          DATA_REFERENCIA == ConfigGet("data_referencia")
        ),
      by = "BATCH_NUM"
    ) |>
    select(DATA_REFERENCIA, everything())

  # Interrompe quando nenhuma tabela qualificada tem ZIP do mes na entrada
  if(nrow(ingestionTableList) == 0L){
    cli_abort("Nenhuma tabela qualificada com ZIP do mês {ConfigGet('data_referencia_edit')}.")
  }

  # Retorna a configuracao do pipeline com a lista de tabelas
  return(ingestionTableList)
}
####
## Fim
#
