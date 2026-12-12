IntegrateLoadTableOracle <- function(loadTable, ingestionContext){

  ## Define a particao de destino: a do mes no APPEND e a unica P_ALL no UPSERT

  # Tabela de destino
  tableName <- loadTable$TABLE_NAME

  # Data do mes de referencia no formato ISO
  referenceDate <- as.character(as.Date(ingestionContext$DATA_REFERENCIA))

  # Modo de carga por mes de referencia
  isAppend <- identical(ingestionContext$LOAD_MODE, "APPEND")

  # Particao nos comandos ALTER, consulta e nome final no UPSERT
  partitionAlter <- "P_ALL"
  partitionQuery <- "PARTITION (P_ALL)"
  partitionName <- "P_ALL"

  # Particao do mes no APPEND, nomeada pela tabela e pela data
  if(isAppend){
    partitionAlter <- paste0("FOR (DATE '", referenceDate, "')")
    partitionQuery <- paste("PARTITION", partitionAlter)
    partitionName <- paste0(
      "P_", tableName, "_DATA_REFERENCIA_", str_remove_all(referenceDate, "-")
    )
  }

  # Descricao da particao integrada
  integratedTable <- list(
    TABLE_NAME = tableName,
    PARTITION_ALTER = partitionAlter,
    PARTITION_QUERY = partitionQuery,
    PARTITION_NAME = partitionName,
    LOAD_DATA_OBJECT_ID = loadTable$LOAD_DATA_OBJECT_ID
  )

  ## Troca a particao pela _LOAD

  # Tag comum aos comandos da tabela
  tableTags <- list(tag_table_name = tableName)

  # Reexecucao apos a troca: o segmento do lote novo ja pertence a tabela final
  isExchanged <- IsLoadSegmentInTableOracle(integratedTable)

  # Troca a particao somente quando ainda nao foi trocada
  if(!isExchanged){
    DuckdbOracleExecute(
      TemplateRender(
        fileTemplate = "oracle_exchange_TABLE_PARTITION.sql",
        tagsTemplate = c(
          tableTags,
          list(
            tag_partition_query = partitionQuery,
            tag_partition_alter = partitionAlter
          )
        )
      )
    )
  }

  ## Reconstroi os indices locais da particao trocada
  DuckdbOracleExecute(
    TemplateRender(
      fileTemplate = "oracle_rebuild_TABLE_UNUSABLE_INDEXES.sql",
      tagsTemplate = tableTags
    )
  )

  # Retorna a descricao da particao integrada
  return(integratedTable)
}
####
## Fim
#
