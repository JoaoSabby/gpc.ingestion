#' @title Montar uma célula com barra horizontal
#'
#' @usage
#' CreateDashboardBarCell(cellValue, maxValue, cellLabel, barStatus = NULL)
#'
#' @description
#' Monta a célula de tabela do painel com uma barra horizontal proporcional ao valor e
#' o rótulo ao lado.
#'
#' @details
#' A largura da barra é \eqn{100 \cdot cellValue / maxValue} por cento, limitada ao
#' intervalo de 0 a 100. A classe CSS recebe o status, quando informado, para colorir a
#' barra.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(CreateDashboardBarCell, code = FALSE), "CreateDashboardBarCell")`
#'
#' @param cellValue Valor numérico escalar da célula.
#' @param maxValue Valor numérico escalar de referência, em geral o maior valor da
#'   coluna.
#' @param cellLabel Texto escalar exibido ao lado da barra.
#' @param barStatus Texto escalar opcional com o status que colore a barra (padrão
#'   \code{NULL}).
#'
#' @return Objeto \code{htmltools} com a célula.
#'
#' @seealso \code{\link{CreateDashboardProfile}}, \code{\link{CreateDashboardOverview}}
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
#' CreateDashboardBarCell(cellValue = 30, maxValue = 120, cellLabel = "30")
#' }
#'
#' @export
CreateDashboardBarCell <- function(cellValue, maxValue, cellLabel, barStatus = NULL){

  ## Calcula a largura da barra, proporcional ao maior valor da coluna

  # Valor e maximo validos para a proporcao
  hasProportion <- !is.na(cellValue) && !is.na(maxValue) && maxValue > 0

  # Sem proporcao valida, a barra fica vazia
  barWidth <- 0

  # Com proporcao valida, calcula a largura
  if(hasProportion){
    barWidth <- round(100 * cellValue / maxValue, 1L)
  }

  ## Monta a classe da barra, com o status quando informado
  barClass <- "gi-bar-fill"

  # Com status informado, acrescenta a classe do status
  if(!is.null(barStatus)){
    barClass <- paste0("gi-bar-fill is-", barStatus)
  }

  ## Monta a barra horizontal com o rotulo ao lado
  barCell <- div(
    class = "gi-bar-cell",
    div(
      class = "gi-bar-track",
      div(
        class = barClass,
        style = paste0("width: ", barWidth, "%")
      )
    ),
    span(class = "gi-bar-label", cellLabel)
  )

  # Retorna a celula com a barra
  return(barCell)
}
####
## Fim
#
