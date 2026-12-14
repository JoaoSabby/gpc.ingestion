#' @title Listar os ZIPs da entrada
#'
#' @usage
#' GenerateZipFilesTable()
#'
#' @description
#' Lista os ZIPs da pasta de entrada que seguem o padrão de nome do projeto, com o lote
#' e o mês de referência de cada um.
#'
#' @details
#' A pasta vem de \code{ConfigGet("path_input")} e o padrão de
#' \code{ConfigGet("zip_name_regex")}, cujo primeiro grupo é o lote (\code{BATCH_NUM})
#' e o segundo, a data de referência \code{AAAAMMDD}.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(GenerateZipFilesTable, code = FALSE), "GenerateZipFilesTable")`
#'
#' @return \code{tibble} com uma linha por ZIP: \code{BATCH_NUM} (inteiro),
#'   \code{DATA_REFERENCIA} (\code{Date}) e \code{SOURCE_ZIP} (caminho completo). Sem
#'   ZIP, o \code{tibble} vem vazio.
#'
#' @seealso \code{\link{IngestCurrent}}, \code{\link{DefineIngestCurrent}},
#'   \code{\link{ComposeIngestionTableList}}
#'
#' @references
#' stringr: str_match. \url{https://stringr.tidyverse.org/reference/str_match.html}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' zipFilesTable <- GenerateZipFilesTable()
#' }
#'
#' @export
GenerateZipFilesTable <- function(){

  ## Lista os ZIPs da entrada no padrao de nome do projeto
  zipNames <- list.files(
    path = ConfigGet("path_input"),
    pattern = ConfigGet("zip_name_regex")
  )

  ## Extrai o lote e a data de referencia do nome de cada ZIP

  # Grupos do padrao: 1 = lote, 2 = data de referencia AAAAMMDD
  zipNameParts <- str_match(zipNames, ConfigGet("zip_name_regex"))

  # Uma linha por ZIP, com o caminho completo
  zipFilesTable <- tibble(
    BATCH_NUM = as.integer(zipNameParts[, 2L]),
    DATA_REFERENCIA = ymd(zipNameParts[, 3L]),
    SOURCE_ZIP = file.path(ConfigGet("path_input"), zipNames)
  )

  # Retorna os ZIPs da entrada com lote e data de referencia
  return(zipFilesTable)
}
####
## Fim
#
