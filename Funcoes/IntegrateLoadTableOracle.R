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

  ## Reexecucao apos a troca: a _LOAD ja tem a versao anterior e a particao a nova
  tableTags <- list(tag_table_name = tableName)
  nLoad <- as.numeric(DuckdbOracleQuery(TemplateRender(
    fileTemplate = "oracle_select_TABLE_LOAD_COUNT.sql", tagsTemplate = tableTags
  ))$N_LOAD)
  if(nLoad != loadTable$LOAD_ROW_COUNT){
    nPartition <- as.numeric(DuckdbOracleQuery(TemplateRender(
      fileTemplate = "oracle_select_TABLE_PARTITION_COUNT.sql",
      tagsTemplate = c(tableTags, list(tag_partition_query = integratedTable$PARTITION_QUERY))
    ))$N_ROWS)
    if(nPartition == loadTable$LOAD_ROW_COUNT){
      DuckdbOracleExecute(TemplateRender(
        fileTemplate = "oracle_rebuild_TABLE_UNUSABLE_INDEXES.sql", tagsTemplate = tableTags
      ))
      return(integratedTable)
    }
    cli_abort(
      "A _LOAD tem {nLoad} linhas e a particao {nPartition}; esperado {loadTable$LOAD_ROW_COUNT}."
    )
  }

  ## Troca a particao pela _LOAD
  DuckdbOracleExecute(TemplateRender(
    fileTemplate = "oracle_exchange_TABLE_PARTITION.sql",
    tagsTemplate = c(tableTags, list(
      tag_partition_query = integratedTable$PARTITION_QUERY,
      tag_partition_alter = partitionAlter
    ))
  ))

  ## Reconstroi os indices locais da particao trocada
  DuckdbOracleExecute(TemplateRender(
    fileTemplate = "oracle_rebuild_TABLE_UNUSABLE_INDEXES.sql", tagsTemplate = tableTags
  ))

  integratedTable
}
####
## Fim
#
