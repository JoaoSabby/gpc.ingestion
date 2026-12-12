CreateDashboardTablePanels <- function(tableNames, createTablePanel){

  ## Monta um bloco por tabela; o seletor de tabela exibe so o bloco escolhido
  tablePanels <- map(
    .x = tableNames,
    .f = function(tableName){

      # Somente o bloco da primeira tabela comeca visivel
      isHidden <- NULL
      if(tableName != tableNames[[1L]]){
        isHidden <- NA
      }

      # Retorna o bloco da tabela
      return(div(
        class        = "gi-table-panel",
        `data-table` = tableName,
        hidden       = isHidden,
        createTablePanel(tableName)
      ))
    }
  )

  # Retorna os blocos de todas as tabelas
  return(tagList(tablePanels))
}
####
## Fim
#
