IsIngestionTableLoaded <- function(ingestionTable){

  ## Conta os manifestos da tabela no mes
  manifestCount <- Db("DI_INGEST_MANIFEST", exibirTabela = FALSE) |>
    filter(
      TABLE_CODE == !!ingestionTable$TABLE_CODE,
      DATA_REFERENCIA == !!as_date(ingestionTable$DATA_REFERENCIA)
    ) |>
    count() |>
    pull(n) |>
    as.numeric()

  # Tabela carregada: ao menos um manifesto no mes
  isLoaded <- (manifestCount > 0L)

  # Retorna TRUE quando a tabela ja tem entrega registrada no mes
  return(isLoaded)
}
####
## Fim
#
