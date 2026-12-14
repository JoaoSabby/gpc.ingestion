DbPull <- function(lazyTable, columnName, logger = TRUE){

  ## Le do banco somente a coluna pedida
  columnTable <- lazyTable |>
    select(all_of(columnName)) |>
    DbCollect(logger = logger)

  ## Extrai os valores da coluna
  columnValues <- columnTable[[columnName]]

  # Retorna os valores da coluna
  return(columnValues)
}
####
## Fim
#
