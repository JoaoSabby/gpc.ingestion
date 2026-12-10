ReconcileTableOracle <- function(integratedTable, enrichedStage){

  ## Linhas na particao de destino apos a troca
  nPartition <- as.numeric(DuckdbOracleQuery(TemplateRender(
    fileTemplate = "oracle_select_TABLE_PARTITION_COUNT.sql",
    tagsTemplate = list(
      tag_table_name = integratedTable$TABLE_NAME,
      tag_partition_query = integratedTable$PARTITION_QUERY
    )
  ))$N_ROWS)

  ## R3: linhas validas = linhas na particao
  validRows <- as.numeric(enrichedStage$MANIFEST$VALID_ROW_COUNT)
  if(nPartition != validRows){
    cli_abort("R3: a particao tem {nPartition} linhas; esperado {validRows} (linhas validas).")
  }

  ## R4: o segmento com o lote copiado pertence a tabela final, e nao a _LOAD
  if(!IsLoadSegmentInTableOracle(integratedTable)){
    cli_abort("R4: o segmento do lote nao esta na tabela {.val {integratedTable$TABLE_NAME}}.")
  }

  ## Contagens do manifesto, acrescidas das linhas carregadas e da particao
  c(
    enrichedStage$MANIFEST,
    list(
      LOADED_ROW_COUNT = nPartition,
      TABLE_NAME = integratedTable$TABLE_NAME,
      PARTITION_ALTER = integratedTable$PARTITION_ALTER,
      PARTITION_NAME = integratedTable$PARTITION_NAME
    )
  )
}
####
## Fim
#
