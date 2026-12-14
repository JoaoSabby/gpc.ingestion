#' @title Formatar números no padrão brasileiro
#'
#' @usage
#' FormatDashboardNumber(numberValue, decimalDigits = 0L)
#'
#' @description
#' Converte números em texto no padrão brasileiro, com ponto de milhar e vírgula
#' decimal.
#'
#' @details
#' Valores ausentes viram texto vazio; o número de casas decimais é fixo.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(FormatDashboardNumber, code = FALSE), "FormatDashboardNumber")`
#'
#' @param numberValue Vetor numérico a formatar.
#' @param decimalDigits Inteiro escalar com o número de casas decimais (padrão
#'   \code{0L}).
#'
#' @return Vetor de caracteres com os números formatados.
#'
#' @seealso \code{\link{FormatDashboardTime}}
#'
#' @references
#' ABNT NBR 5891:2014. Regras de arredondamento na numeração decimal.
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' FormatDashboardNumber(numberValue = 1234567.891, decimalDigits = 2L)
#' }
#'
#' @export
FormatDashboardNumber <- function(numberValue, decimalDigits = 0L){

  ## Converte para o formato brasileiro
  formattedNumber <- formatC(
    x            = as.numeric(numberValue),
    format       = "f",
    digits       = decimalDigits,
    big.mark     = ".",
    decimal.mark = ","
  )

  # Valor ausente vira travessao
  formattedNumber[is.na(numberValue)] <- "—"

  # Retorna os numeros como texto
  return(formattedNumber)
}
####
## Fim
#
