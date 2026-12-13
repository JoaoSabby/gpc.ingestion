ConformTable <- function(typedTable, tableRules, tableStructure){

  ## Grava as linhas sem nao conformidade, com as colunas na ordem do Oracle

  # Tabela de destino
  tableName <- typedTable$TABLE_NAME

  # Colunas da tabela de destino entre aspas, na ordem do Oracle
  columnNames <- paste0('"', tableStructure$COLUMNS[[1L]]$COLUMN_NAME, '"')

  # Grava a tabela conformada no catalogo qk
  DuckdbExecuteTemplate(
    fileTemplate = "duckdb_create_TABLE_CONFORMED.sql",
    tagsTemplate = list(
      tag_table_name = tableName,
      tag_column_names = str_flatten(columnNames, collapse = ", ")
    )
  )

  ## R2: lidas = validas + rejeitadas, com contagem independente da tabela conformada

  # Nome da tabela conformada
  conformedName <- paste0(tableName, "_CONFORMED")

  # Linhas gravadas na tabela conformada
  conformedRows <- tbl(DuckdbConnection(), I(paste0("qk.main.", conformedName))) |>
    count() |>
    pull(n) |>
    as.numeric()

  # Linhas validas esperadas pela validacao das regras da tabela
  expectedRows <- tableRules$VALID_ROW_COUNT

  # Interrompe quando a tabela conformada diverge das linhas validas
  if(conformedRows != expectedRows){
    cli_abort("R2: tabela conformada com {conformedRows} linhas; esperado {expectedRows}.")
  }

  ## Aponta para a tabela conformada

  # Tabela conformada no catalogo qk
  typedTable$STAGE_TABLE <- conformedName

  # Linhas validas, para o manifesto
  typedTable$VALID_ROW_COUNT <- conformedRows

  # Retorna a tabela conformada
  return(typedTable)
}
####
## Fim
#
