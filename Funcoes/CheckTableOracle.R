CheckTableOracle <- function(sourceBatch){

  ## Le do dicionario do Oracle o particionamento da tabela de destino

  # Nome da tabela de destino
  tableName <- sourceBatch$TABLE_NAME

  # Particionamento da tabela: uma linha quando a tabela existe no esquema BDQ, sem linha quando nao
  oraclePartitioning <- DuckdbOracleQueryTemplate(
    fileTemplate = "oracle_select_TABLE_PARTITIONING.sql",
    tagsTemplate = list(tag_table_name = tableName)
  )

  ## Confere a existencia da tabela de destino

  # Tabela presente no esquema BDQ
  isTargetTable <- (nrow(oraclePartitioning) == 1L)

  # Interrompe quando a tabela nao existe
  if(!isTargetTable){
    cli_abort("Tabela {.val BDQ.{tableName}} inexistente.")
  }

  ## Confere o particionamento conforme o modo de carga

  # Modo de carga da tabela
  loadMode <- sourceBatch$LOAD_MODE

  # Particao range por DATA_REFERENCIA
  isRangeByReference <- identical(oraclePartitioning$PARTITIONING_TYPE, "RANGE") &&
    identical(oraclePartitioning$PARTITION_KEY, "DATA_REFERENCIA")

  # Particao interval, que cria a particao do mes na carga
  hasInterval <- !is.na(oraclePartitioning$INTERVAL)

  # Tabela pronta para o modo APPEND
  isAppendReady <- (isRangeByReference && hasInterval)

  # Tabela com uma unica particao
  hasSinglePartition <- (oraclePartitioning$PARTITION_COUNT == 1L)

  # Particao unica chamada P_ALL
  hasPartitionAll <- (oraclePartitioning$N_PARTITION_ALL == 1L)

  # Tabela pronta para o modo UPSERT
  isUpsertReady <- (hasSinglePartition && hasPartitionAll)

  # Tabela em carga por mes
  isAppend <- (loadMode == "APPEND")

  # Tabela em carga total
  isUpsert <- (loadMode == "UPSERT")

  # Interrompe quando a tabela APPEND nao tem particao interval por DATA_REFERENCIA
  if(isAppend && !isAppendReady){
    cli_abort("Tabela APPEND {.val BDQ.{tableName}} sem partição interval por DATA_REFERENCIA.")
  }

  # Interrompe quando a tabela UPSERT nao tem a particao unica P_ALL
  if(isUpsert && !isUpsertReady){
    cli_abort("Tabela UPSERT {.val BDQ.{tableName}} deve ter uma única partição P_ALL.")
  }

  ## Registra a tabela conferida no log do pipeline
  log_info(
    TABLE_NAME        = tableName,
    LOAD_MODE         = loadMode,
    PARTITIONING_TYPE = oraclePartitioning$PARTITIONING_TYPE
  )

  ## Monta a descricao da tabela de destino conferida
  targetTable <- tibble(
    TABLE_NAME = tableName,
    LOAD_MODE  = loadMode
  )

  # Retorna a tabela de destino conferida
  return(targetTable)
}
####
## Fim
#
