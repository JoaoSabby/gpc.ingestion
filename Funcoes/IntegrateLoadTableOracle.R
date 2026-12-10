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

  ## Reexecucao apos a troca: a _LOAD marcada pelo evento ja guarda a versao anterior
  tableTags <- list(tag_table_name = tableName)
  eventTags <- c(tableTags, list(tag_event_id = ingestionContext$ID_DI_LOAD_EVENT))
  nExchanged <- as.numeric(DuckdbOracleQuery(TemplateRender(
    fileTemplate = "oracle_select_TABLE_LOAD_COMMENT.sql", tagsTemplate = eventTags
  ))$N_EXCHANGED)
  if(nExchanged == 0){
    DuckdbOracleExecute(TemplateRender(
      fileTemplate = "oracle_exchange_TABLE_PARTITION.sql",
      tagsTemplate = c(eventTags, list(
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
