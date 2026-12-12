ReconcileTableOracle <- function(integratedTable, enrichedStage){

  ## R3: linhas validas = linhas na particao

  # Linhas na particao de destino apos a troca, contadas no Oracle
  nPartition <- DuckdbOracleQuery(
    TemplateRender(
      fileTemplate = "oracle_select_TABLE_PARTITION_COUNT.sql",
      tagsTemplate = list(
        tag_table_name = integratedTable$TABLE_NAME,
        tag_partition_query = integratedTable$PARTITION_QUERY
      )
    )
  )$N_ROWS |>
    as.numeric()

  # Linhas validas do stage
  validRows <- as.numeric(enrichedStage$MANIFEST$VALID_ROW_COUNT)

  # Interrompe quando a particao diverge das linhas validas
  if(nPartition != validRows){
    cli_abort("R3: a particao tem {nPartition} linhas; esperado {validRows} (linhas validas).")
  }

  ## R4: o segmento com o lote copiado pertence a tabela final, e nao a _LOAD

  # Segmento do lote na tabela final
  isLoadSegmentInTable <- IsLoadSegmentInTableOracle(integratedTable)

  # Interrompe quando o segmento nao esta na tabela final
  if(!isLoadSegmentInTable){
    cli_abort("R4: o segmento do lote nao esta na tabela {.val {integratedTable$TABLE_NAME}}.")
  }

  ## Acrescenta as linhas carregadas e a particao as contagens do manifesto
  reconciledCounts <- c(
    enrichedStage$MANIFEST,
    list(
      LOADED_ROW_COUNT = nPartition,
      TABLE_NAME = integratedTable$TABLE_NAME,
      PARTITION_ALTER = integratedTable$PARTITION_ALTER,
      PARTITION_NAME = integratedTable$PARTITION_NAME
    )
  )

  # Retorna as contagens reconciliadas
  return(reconciledCounts)
}
####
## Fim
#
