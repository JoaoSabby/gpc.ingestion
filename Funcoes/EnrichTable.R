EnrichTable <- function(validatedTable){

  ## Define a tabela enriquecida: a propria tabela validada, quando nao ha enriquecimento
  LoggerPipelineBlock(
    "Define a tabela enriquecida: a propria tabela validada, quando nao ha enriquecimento"
  )

  # Nome da funcao de enriquecimento propria da tabela
  enrichFunction <- paste0("EnrichTable_", validatedTable$TABLE_NAME)

  # Tabela enriquecida; sem funcao propria, igual a validada
  enrichedTable <- validatedTable

  # Sem funcao de enriquecimento, segue com a tabela validada
  if(!exists(enrichFunction, mode = "function")){
    return(enrichedTable)
  }

  ## Acrescenta ou melhora colunas: a funcao da tabela atualiza a propria tabela de trabalho
  LoggerPipelineBlock(
    "Acrescenta ou melhora colunas: a funcao da tabela atualiza a propria tabela de trabalho"
  )
  exec(enrichFunction, validatedTable)

  ## Confere que o enriquecimento manteve as linhas
  LoggerPipelineBlock("Confere que o enriquecimento manteve as linhas")

  # Linhas da tabela depois do enriquecimento
  enrichedRowCount <- tbl(DuckdbConnection(), I(validatedTable$SOURCE_TABLE)) |>
    count() |>
    DbPull("n") |>
    as.integer64()

  # Interrompe quando o enriquecimento mudou a quantidade de linhas
  if(enrichedRowCount != validatedTable$TOTAL_ROW_COUNT){
    cli_abort("{.fn {enrichFunction}} mudou a quantidade de linhas.")
  }

  # Retorna a tabela enriquecida
  return(enrichedTable)
}
####
## Fim
#
