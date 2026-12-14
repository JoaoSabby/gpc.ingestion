#' @title Montar os blocos por tabela de uma aba do painel
#'
#' @usage
#' CreateDashboardTablePanels(tableNames, createTablePanel)
#'
#' @description
#' Monta um bloco por tabela com a função informada; o seletor de tabela do painel
#' exibe só o bloco escolhido.
#'
#' @details
#' O primeiro bloco fica visível e os demais ocultos, identificados pelo nome da
#' tabela.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(CreateDashboardTablePanels, code = FALSE), "CreateDashboardTablePanels")`
#'
#' @param tableNames Vetor de caracteres com os nomes das tabelas, na ordem do seletor.
#' @param createTablePanel Função que recebe o nome de uma tabela e devolve o conteúdo
#'   do bloco.
#'
#' @return Lista de objetos \code{htmltools}, um por tabela.
#'
#' @seealso \code{\link{CreateIngestionDashboard}}
#'
#' @references
#' Cheng, J. et al. htmltools: Tools for HTML.
#' \url{https://rstudio.github.io/htmltools/}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' CreateDashboardTablePanels(
#'   tableNames = tableNames,
#'   createTablePanel = function(tableName) tags$p(tableName)
#' )
#' }
#'
#' @export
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
