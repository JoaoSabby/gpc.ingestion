LoadTableOracle <- function(stageTableOracle){

  ## Le a tabela do mes gravada pela IngestCurrent
  ingestionTable <- ConfigGet("ingestion_table")

  ## Define a particao de destino: a do mes no APPEND e a unica P_ALL no UPSERT

  # Tabela de destino
  tableName <- stageTableOracle$TABLE_NAME

  # Data do mes de referencia no formato ISO
  referenceDate <- as.character(as_date(ingestionTable$DATA_REFERENCIA))

  # Modo de carga por mes de referencia
  isAppend <- identical(ingestionTable$LOAD_MODE, "APPEND")

  # Particao do UPSERT nos comandos ALTER
  partitionAlter <- "P_ALL"

  # Particao do UPSERT nas consultas
  partitionQuery <- "PARTITION (P_ALL)"

  # Nome final da particao do UPSERT
  partitionName <- "P_ALL"

  # Particao do mes no APPEND, nomeada pela tabela e pela data
  if(isAppend){
    partitionAlter <- paste0("FOR (DATE '", referenceDate, "')")
    partitionQuery <- paste("PARTITION", partitionAlter)
    partitionName <- paste0(
      "P_", tableName, "_DATA_REFERENCIA_", str_remove_all(referenceDate, "-")
    )
  }

  ## Substitui as linhas da particao pelo lote da _STAGE em uma unica transacao
  DuckdbOracleExecute(
    TemplateRender(
      fileTemplate = "oracle_insert_TABLE_FROM_STAGE.sql",
      tagsTemplate = list(
        tag_table_name      = tableName,
        tag_partition_query = partitionQuery,
        tag_partition_alter = partitionAlter,
        tag_column_names    = str_flatten(stageTableOracle$COLUMN_NAMES[[1L]], ", ")
      )
    )
  )

  ## Descreve a particao carregada
  loadedTable <- tibble(
    TABLE_NAME      = tableName,
    PARTITION_ALTER = partitionAlter,
    PARTITION_QUERY = partitionQuery,
    PARTITION_NAME  = partitionName
  )

  # Retorna a descricao da particao carregada
  return(loadedTable)
}
####
## Fim
#
