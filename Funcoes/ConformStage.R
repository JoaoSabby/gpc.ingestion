ConformStage <- function(validStage, validBatch, tableConstraints){

  ## Grava as linhas sem nao conformidade, com as colunas na ordem do Oracle

  # Tabela de destino
  tableName <- validStage$TABLE_NAME

  # Colunas da tabela de destino entre aspas, na ordem do Oracle
  columnNames <- paste0('"', tableConstraints$columns$COLUMN_NAME, '"')

  # Grava a tabela conformada no catalogo qk
  DuckdbExecuteTemplate(
    fileTemplate = "duckdb_create_TABLE_CONFORMED.sql",
    tagsTemplate = list(
      tag_table_name   = tableName,
      tag_column_names = str_flatten(columnNames, collapse = ", ")
    )
  )

  ## R2: lidas = validas + rejeitadas, com contagem independente da tabela conformada

  # Nome da tabela conformada
  conformedTable <- paste0(tableName, "_CONFORMED")

  # Linhas gravadas na tabela conformada
  conformedRows <- tbl(DuckdbConnection(), I(paste0("qk.main.", conformedTable))) |>
    count() |>
    pull(n) |>
    as.numeric()

  # Linhas validas esperadas pela validacao do lote
  expectedRows <- validBatch$VALID_ROW_COUNT

  # Interrompe quando a tabela conformada diverge das linhas validas
  if(conformedRows != expectedRows){
    cli_abort("R2: tabela conformada com {conformedRows} linhas; esperado {expectedRows}.")
  }

  ## Aponta o stage para a tabela conformada

  # Tabela conformada no catalogo qk
  validStage$STAGE_TABLE <- conformedTable

  # Linhas validas, para o manifesto
  validStage$MANIFEST$VALID_ROW_COUNT <- conformedRows

  # Retorna o stage conformado
  return(validStage)
}
####
## Fim
#
