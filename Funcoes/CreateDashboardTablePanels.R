CreateDashboardTablePanels <- function(tableNames, createTablePanel){

  ## Monta um bloco por tabela; o seletor de tabela exibe so o bloco escolhido
  tablePanels <- map(
    .x = tableNames,
    .f = function(tableName){

      # Somente o bloco da primeira tabela comeca visivel
      isHidden <- NULL

      # As demais tabelas comecam ocultas
      if(tableName != tableNames[[1L]]){
        isHidden <- NA
      }

      # Monta o bloco da tabela
      tablePanel <- div(
        class        = "gi-table-panel",
        `data-table` = tableName,
        hidden       = isHidden,
        createTablePanel(tableName)
      )

      # Retorna o bloco da tabela
      return(tablePanel)
    }
  )

  # Junta os blocos de todas as tabelas
  tablePanelList <- tagList(tablePanels)

  # Retorna os blocos de todas as tabelas
  return(tablePanelList)
}
####
## Fim
#
