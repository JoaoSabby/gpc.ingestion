IsIngestionTableLoaded <- function(ingestionTable){

  ## Conta as entregas concluidas da tabela no mes; entrega interrompida nao conta
  manifestCount <- Db("DI_INGEST_MANIFEST", exibirTabela = FALSE) |>
    filter(
      TABLE_CODE == !!ingestionTable$TABLE_CODE,
      DATA_REFERENCIA == !!as_date(ingestionTable$DATA_REFERENCIA),
      INGEST_PHASE == "CONCLUDED"
    ) |>
    count() |>
    pull(n) |>
    as.numeric()

  # Tabela carregada: ao menos uma entrega concluida no mes
  isLoaded <- (manifestCount > 0L)

  # Retorna TRUE quando a tabela ja tem entrega concluida no mes
  return(isLoaded)
}
####
## Fim
#
