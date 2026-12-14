#' @title Montar um indicador do painel
#'
#' @usage
#' CreateDashboardKpi(kpiLabel, kpiValue, kpiNote = NULL, kpiStatus = NULL)
#'
#' @description
#' Monta o cartão de um indicador do painel, com rótulo, valor e nota opcional.
#'
#' @details
#' O status, quando informado, entra na classe CSS e colore só a borda superior do
#' cartão.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(CreateDashboardKpi, code = FALSE), "CreateDashboardKpi")`
#'
#' @param kpiLabel Texto escalar com o rótulo do indicador.
#' @param kpiValue Texto ou número escalar com o valor exibido.
#' @param kpiNote Texto escalar opcional exibido abaixo do valor (padrão \code{NULL}).
#' @param kpiStatus Texto escalar opcional com o status do indicador (padrão
#'   \code{NULL}).
#'
#' @return Objeto \code{htmltools} com o indicador.
#'
#' @seealso \code{\link{CreateDashboardOverview}},
#'   \code{\link{CreateDashboardExecution}}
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
#' CreateDashboardKpi(kpiLabel = "Tabelas", kpiValue = "4", kpiStatus = "ok")
#' }
#'
#' @export
CreateDashboardKpi <- function(kpiLabel, kpiValue, kpiNote = NULL, kpiStatus = NULL){

  ## Monta a classe do indicador; o status colore so a borda superior
  kpiClass <- "gi-kpi"

  # Com status informado, acrescenta a classe do status
  if(!is.null(kpiStatus)){
    kpiClass <- paste0("gi-kpi is-", kpiStatus)
  }

  ## Monta a nota, quando informada
  kpiNoteTag <- NULL

  # Com nota informada, monta a nota
  if(!is.null(kpiNote)){
    kpiNoteTag <- div(class = "gi-kpi-note", kpiNote)
  }

  ## Monta o indicador com rotulo, valor e nota
  kpiTag <- div(
    class = kpiClass,
    div(class = "gi-kpi-label", kpiLabel),
    div(class = "gi-kpi-value", kpiValue),
    kpiNoteTag
  )

  # Retorna o indicador
  return(kpiTag)
}
####
## Fim
#
