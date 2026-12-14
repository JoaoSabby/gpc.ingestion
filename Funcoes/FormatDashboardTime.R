#' @title Formatar instantes no padrão brasileiro
#'
#' @usage
#' FormatDashboardTime(timeValue)
#'
#' @description
#' Converte instantes em texto no formato DD/MM/AAAA HH:MM, no fuso local.
#'
#' @details
#' O instante passa primeiro pelo texto ISO 8601 (AAAA-MM-DDTHH:MM:SS) e é reordenado
#' para o formato brasileiro.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(FormatDashboardTime, code = FALSE), "FormatDashboardTime")`
#'
#' @param timeValue Vetor de instantes (\code{POSIXct}).
#'
#' @return Vetor de caracteres com os instantes formatados.
#'
#' @seealso \code{\link{FormatDashboardNumber}}
#'
#' @references
#' ISO 8601-1:2019. Date and time: Representations for information interchange.
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' FormatDashboardTime(Sys.time())
#' }
#'
#' @export
FormatDashboardTime <- function(timeValue){

  ## Converte para texto ISO 8601 no fuso local (AAAA-MM-DDTHH:MM:SS)
  isoTime <- format_ISO8601(timeValue)

  ## Reordena para o formato brasileiro DD/MM/AAAA HH:MM
  formattedTime <- paste0(
    str_sub(isoTime, 9L, 10L), "/",
    str_sub(isoTime, 6L, 7L), "/",
    str_sub(isoTime, 1L, 4L), " ",
    str_sub(isoTime, 12L, 16L)
  )

  # Retorna o instante como texto
  return(formattedTime)
}
####
## Fim
#
