ConformTable <- function(tableRules, tableStructure){

  ## Seleciona as colunas tipadas: as do Oracle presentes na view tipada, na ordem do Oracle
  conformedColumns <- intersect(
    tableStructure$COLUMNS[[1L]]$COLUMN_NAME,
    tbl(DuckdbConnection(), I(paste0("qk.main.", tableRules$TABLE_NAME, "_TYPED"))) |>
      colnames()
  )

  ## Grava as linhas sem nao conformidade, so com as colunas tipadas
  DuckdbExecuteTemplate(
    fileTemplate = "duckdb_create_TABLE_CONFORMED.sql",
    tagsTemplate = list(
      tag_table_name = tableRules$TABLE_NAME,
      tag_column_names = stri_flatten(paste0('"', conformedColumns, '"'), collapse = ", ")
    )
  )

  ## R2: linhas conformadas iguais as linhas validas (lidas - rejeitadas)

  # Linhas gravadas na tabela conformada
  conformedRowCount <- tbl(
    DuckdbConnection(),
    I(paste0("qk.main.", tableRules$TABLE_NAME, "_CONFORMED"))
  ) |>
    count() |>
    pull(n) |>
    as.integer64()

  # Interrompe quando a tabela conformada diverge das linhas validas
  if(conformedRowCount != tableRules$VALID_ROW_COUNT){
    cli_abort("R2: {conformedRowCount} linhas conformadas; esperado {tableRules$VALID_ROW_COUNT}.")
  }

  ## Monta a tabela conformada: chave da carga, tabela de destino, tabela e linhas
  conformedTable <- tibble(
    TABLE_CODE = tableRules$TABLE_CODE,
    DATA_REFERENCIA = tableRules$DATA_REFERENCIA,
    TABLE_NAME = tableRules$TABLE_NAME,
    CONFORMED_TABLE = paste0(tableRules$TABLE_NAME, "_CONFORMED"),
    CONFORMED_ROW_COUNT = conformedRowCount
  )

  # Retorna a tabela conformada
  return(conformedTable)
}
####
## Fim
#
