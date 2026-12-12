ReconcileTableOracle <- function(loadedTable, enrichedStage){

  ## R3: linhas validas = linhas na particao

  # Linhas na particao de destino apos a carga, contadas no Oracle
  partitionRows <- DuckdbOracleQuery(
    TemplateRender(
      fileTemplate = "oracle_select_TABLE_PARTITION_COUNT.sql",
      tagsTemplate = list(
        tag_table_name      = loadedTable$TABLE_NAME,
        tag_partition_query = loadedTable$PARTITION_QUERY
      )
    )
  )$N_ROWS |>
    as.numeric()

  # Linhas validas do stage
  validRows <- as.numeric(enrichedStage$MANIFEST$VALID_ROW_COUNT)

  # Interrompe quando a particao diverge das linhas validas
  if(partitionRows != validRows){
    cli_abort(
      "R3: a partição tem {partitionRows} linhas; esperado {validRows} (linhas válidas)."
    )
  }

  ## Acrescenta as linhas carregadas e a particao as contagens do manifesto
  reconciledCounts <- c(
    enrichedStage$MANIFEST,
    list(
      LOADED_ROW_COUNT = partitionRows,
      TABLE_NAME       = loadedTable$TABLE_NAME,
      PARTITION_ALTER  = loadedTable$PARTITION_ALTER,
      PARTITION_NAME   = loadedTable$PARTITION_NAME
    )
  )

  # Retorna as contagens reconciliadas
  return(reconciledCounts)
}
####
## Fim
#
