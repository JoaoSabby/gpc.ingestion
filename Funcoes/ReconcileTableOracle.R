ReconcileTableOracle <- function(stageTableOracle, loadedTable){

  ## R3: linhas na particao de destino iguais as linhas da _STAGE

  # Linhas na particao de destino apos a carga, contadas no Oracle
  loadedRowCount <- DuckdbOracleQuery(
    TemplateRender(
      fileTemplate = "oracle_select_TABLE_PARTITION_COUNT.sql",
      tagsTemplate = list(
        tag_table_name = loadedTable$TABLE_NAME,
        tag_partition_query = loadedTable$PARTITION_QUERY
      )
    )
  )$N_ROWS |>
    as.integer64()

  # Interrompe quando a particao diverge da _STAGE
  if(loadedRowCount != stageTableOracle$STAGE_ROW_COUNT){
    cli_abort(
      "R3: partição com {loadedRowCount} linhas; esperado {stageTableOracle$STAGE_ROW_COUNT}."
    )
  }

  ## Monta a particao conferida: chave da carga, tabela, particao e linhas carregadas
  reconciledTable <- loadedTable |>
    mutate(LOADED_ROW_COUNT = loadedRowCount) |>
    select(-PARTITION_QUERY)

  # Retorna a particao conferida
  return(reconciledTable)
}
####
## Fim
#
