#' @title Extrair do ZIP o arquivo de layout da tabela
#'
#' @usage
#' ExtractSourceLayoutFile(sourceDataFile)
#'
#' @description
#' Extrai do ZIP de origem o arquivo de layout da tabela para a pasta
#' \code{extracted_txt} do store e devolve sua descrição.
#'
#' @details
#' Usa a mesma pasta de extração do TXT de dados, removida pela
#' \code{\link{DropWorkTables}} no Teardown. No reprocesso, o arquivo existente é
#' sobrescrito.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(ExtractSourceLayoutFile, code = FALSE), "ExtractSourceLayoutFile")`
#'
#' @param sourceDataFile \code{tibble} devolvido por \code{\link{ExtractSourceDataFile}}, com
#'   \code{SOURCE_ZIP} e \code{LAYOUT_ENTRY}. O layout só é extraído depois do manifesto.
#'
#' @return \code{tibble} de uma linha com \code{TABLE_CODE}, \code{DATA_REFERENCIA},
#'   \code{TABLE_NAME}, \code{FILE_PATH} e \code{SOURCE_FILE}.
#'
#' @seealso \code{\link{ExtractSourceDataFile}}, \code{\link{LoadSourceLayout}}
#'
#' @references
#' zip: Cross-Platform zip Compression. \url{https://r-lib.github.io/zip/}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' sourceLayoutFile <- ExtractSourceLayoutFile(sourceDataFile = sourceDataFile)
#' }
#'
#' @export
ExtractSourceLayoutFile <- function(sourceDataFile){

  ## Prepara a pasta de extracao no store do pipeline
  LoggerPipelineBlock("Prepara a pasta de extracao no store do pipeline")

  # Pasta dos arquivos extraidos, removida pela DropWorkTables no Teardown
  pathExtract <- file.path(tar_path_store(), "extracted_txt")

  # Cria a pasta quando ainda nao existe
  DirCreate(pathExtract)

  ## Extrai do ZIP o layout da tabela
  LoggerPipelineBlock("Extrai do ZIP o layout da tabela")

  # Extrai o layout conferido na Setup; no reprocesso, sobrescreve o arquivo existente
  unzip(
    zipfile = sourceDataFile$SOURCE_ZIP,
    files = sourceDataFile$LAYOUT_ENTRY,
    overwrite = TRUE,
    exdir = pathExtract
  )

  # Caminho do layout extraido
  sourceLayoutPath <- file.path(pathExtract, sourceDataFile$LAYOUT_ENTRY)

  ## Descreve o layout extraido
  LoggerPipelineBlock("Descreve o layout extraido")

  # Chave da carga e descricao do layout
  sourceLayoutFile <- tibble(
    TABLE_CODE = sourceDataFile$TABLE_CODE,
    DATA_REFERENCIA = sourceDataFile$DATA_REFERENCIA,
    TABLE_NAME = sourceDataFile$TABLE_NAME,
    FILE_PATH = sourceLayoutPath,
    SOURCE_FILE = sourceDataFile$LAYOUT_ENTRY
  )

  # Retorna a chave da carga e a descricao do layout
  return(sourceLayoutFile)
}
####
## Fim
#
