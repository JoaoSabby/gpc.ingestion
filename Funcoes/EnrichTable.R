EnrichTable <- function(conformedTable){

  ## Define a tabela final: a conformada, quando a tabela nao tem colunas derivadas

  # Nome da funcao de enriquecimento propria da tabela
  enrichFunction <- paste0("EnrichTable_", conformedTable$TABLE_NAME)

  # Tabela final no catalogo qk e suas linhas
  enrichedTable <- tibble(
    TABLE_CODE = conformedTable$TABLE_CODE,
    DATA_REFERENCIA = conformedTable$DATA_REFERENCIA,
    TABLE_NAME = conformedTable$TABLE_NAME,
    ENRICHED_TABLE = conformedTable$CONFORMED_TABLE,
    ENRICHED_ROW_COUNT = conformedTable$CONFORMED_ROW_COUNT
  )

  # Sem funcao de enriquecimento, a tabela conformada e a final
  if(!exists(enrichFunction, mode = "function")){
    return(enrichedTable)
  }

  ## Acrescenta as colunas derivadas: a funcao da tabela grava a tabela final e devolve o nome
  enrichedTable$ENRICHED_TABLE <- exec(enrichFunction, conformedTable)

  ## Confere que o enriquecimento manteve as linhas

  # Linhas da tabela enriquecida
  enrichedTable$ENRICHED_ROW_COUNT <- tbl(
    DuckdbConnection(),
    I(paste0("qk.main.", enrichedTable$ENRICHED_TABLE))
  ) |>
    count() |>
    pull(n) |>
    as.integer64()

  # Interrompe quando o enriquecimento mudou a quantidade de linhas
  if(enrichedTable$ENRICHED_ROW_COUNT != conformedTable$CONFORMED_ROW_COUNT){
    cli_abort("{.fn {enrichFunction}} mudou a quantidade de linhas.")
  }

  # Retorna a tabela enriquecida
  return(enrichedTable)
}
####
## Fim
#
