CheckTableOracle <- function(sourceZip){

  ## Confere a existencia da tabela de destino no esquema BDQ
  LoggerPipelineBlock("Confere a existencia da tabela de destino no esquema BDQ")

  # Nome da tabela de destino
  tableName <- sourceZip$TABLE_NAME

  # Tabelas do esquema BDQ com o nome da tabela de destino; tabela do sistema pede o oraduck
  tableCount <- Db("ALL_TABLES", driverOracle = "duckdb_oraduck", exibirTabela = FALSE) |>
    select(OWNER, TABLE_NAME) |>
    filter(
      OWNER == "BDQ",
      TABLE_NAME == !!tableName
    ) |>
    count() |>
    DbPull("n")

  # Tabela presente no esquema BDQ
  isTargetTable <- (tableCount == 1L)

  # Interrompe quando a tabela nao existe
  if(!isTargetTable){
    cli_abort("Tabela {.val BDQ.{tableName}} inexistente.")
  }

  ## Registra a tabela conferida no log do pipeline
  LoggerPipelineBlock(
    blockDescription = "Registra a tabela conferida no log do pipeline",
    TABLE_NAME = tableName
  )

  ## Monta a descricao da tabela de destino conferida
  LoggerPipelineBlock("Monta a descricao da tabela de destino conferida")
  targetTable <- tibble(
    TABLE_CODE = sourceZip$TABLE_CODE,
    DATA_REFERENCIA = sourceZip$DATA_REFERENCIA,
    TABLE_NAME = tableName,
    LOAD_MODE = sourceZip$LOAD_MODE
  )

  # Retorna a tabela de destino conferida
  return(targetTable)
}
####
## Fim
#
