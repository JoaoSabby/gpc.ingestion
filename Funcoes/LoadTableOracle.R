LoadTableOracle <- function(stageTableOracle, tableStructure){

  ## Define a particao de destino: a do mes no APPEND e a unica P_ALL no UPSERT

  # Carga por mes de referencia
  isAppend <- identical(ConfigGet("ingestion_table")$LOAD_MODE, "APPEND")

  # Particao de destino: a do mes no APPEND e a unica P_ALL no UPSERT
  loadedTable <- tibble(
    TABLE_CODE = stageTableOracle$TABLE_CODE,
    DATA_REFERENCIA = stageTableOracle$DATA_REFERENCIA,
    TABLE_NAME = stageTableOracle$TABLE_NAME,
    PARTITION_ALTER = fifelse(
      isAppend,
      paste0("FOR (DATE '", stageTableOracle$DATA_REFERENCIA, "')"),
      "P_ALL"
    ),
    PARTITION_QUERY = fifelse(
      isAppend,
      paste0("PARTITION FOR (DATE '", stageTableOracle$DATA_REFERENCIA, "')"),
      "PARTITION (P_ALL)"
    ),
    PARTITION_NAME = fifelse(
      isAppend,
      paste0(
        "P_", stageTableOracle$TABLE_NAME, "_DATA_REFERENCIA_",
        stri_replace_all_fixed(stageTableOracle$DATA_REFERENCIA, "-", "")
      ),
      "P_ALL"
    )
  )

  ## Substitui as linhas da particao pelas da _STAGE em uma unica transacao
  DuckdbOracleExecute(
    TemplateRender(
      fileTemplate = "oracle_insert_TABLE_FROM_STAGE.sql",
      tagsTemplate = list(
        tag_table_name = loadedTable$TABLE_NAME,
        tag_partition_query = loadedTable$PARTITION_QUERY,
        tag_partition_alter = loadedTable$PARTITION_ALTER,
        tag_column_names = stri_flatten(tableStructure$COLUMNS[[1L]]$COLUMN_NAME, collapse = ", ")
      )
    )
  )

  # Retorna a particao carregada
  return(loadedTable)
}
####
## Fim
#
