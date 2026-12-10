CreateDashboardTablePanels <- function(tableNames, createTablePanel){

  ## Um bloco por tabela; o seletor de tabela exibe so o bloco escolhido
  tagList(lapply(tableNames, function(tableName){
    div(
      class = "gi-table-panel",
      `data-table` = tableName,
      hidden = if(tableName != tableNames[1]) NA,
      createTablePanel(tableName)
    )
  }))
}
####
## Fim
#
