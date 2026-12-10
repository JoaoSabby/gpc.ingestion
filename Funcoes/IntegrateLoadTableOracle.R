IntegrateLoadTableOracle <- function(loadTable, ingestionContext){

  ## Particao de destino: a do mes no APPEND e a unica P_ALL no UPSERT
  tableName <- loadTable$TABLE_NAME
  isAppend <- identical(ingestionContext$LOAD_MODE, "APPEND")
  referenceDate <- format(ingestionContext$DATA_REFERENCIA)
  partitionAlter <- if(isAppend) sprintf("FOR (DATE '%s')", referenceDate) else "P_ALL"
  integratedTable <- list(
    TABLE_NAME = tableName,
    PARTITION_ALTER = partitionAlter,
    PARTITION_QUERY = sprintf("PARTITION %s", if(isAppend) partitionAlter else "(P_ALL)"),
    PARTITION_NAME = if(isAppend){
      sprintf(
        "P_%s_DATA_REFERENCIA_%s", tableName, format(ingestionContext$DATA_REFERENCIA, "%Y%m%d")
      )
    } else {
      "P_ALL"
    }
  )

  ## Reexecucao apos a troca: o segmento do lote novo ja pertence a tabela final
  tableTags <- list(tag_table_name = tableName)
  integratedTable$LOAD_DATA_OBJECT_ID <- loadTable$LOAD_DATA_OBJECT_ID
  isExchanged <- IsLoadSegmentInTableOracle(integratedTable)
  if(!isExchanged){
    DuckdbOracleExecute(TemplateRender(
      fileTemplate = "oracle_exchange_TABLE_PARTITION.sql",
      tagsTemplate = c(tableTags, list(
        tag_partition_query = integratedTable$PARTITION_QUERY,
        tag_partition_alter = partitionAlter
      ))
    ))
  }

  ## Reconstroi os indices locais da particao trocada
  DuckdbOracleExecute(TemplateRender(
    fileTemplate = "oracle_rebuild_TABLE_UNUSABLE_INDEXES.sql", tagsTemplate = tableTags
  ))

  integratedTable
}
####
## Fim
#
