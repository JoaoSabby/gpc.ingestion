#' @title Extrair do ZIP o arquivo de layout da tabela
#'
#' @usage
#' ExtractSourceLayoutFile(ingestManifest)
#'
#' @description
#' Extrai do ZIP de origem o arquivo de layout da tabela para a pasta
#' \code{extracted_txt} do store e devolve sua descrição.
#'
#' @details
#' Usa a mesma pasta de extração do TXT de dados, removida pela
#' \code{\link{DropWorkTables}} na Conclusion. No reprocesso, o arquivo existente é
#' sobrescrito.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(ExtractSourceLayoutFile, code = FALSE), "ExtractSourceLayoutFile")`
#'
#' @param ingestManifest \code{tibble} devolvido por \code{\link{CreateManifest}}, com
#'   \code{SOURCE_ZIP} e \code{LAYOUT_ENTRY}. O layout só é extraído depois do manifesto.
#'
#' @return \code{tibble} de uma linha com \code{TABLE_CODE}, \code{DATA_REFERENCIA},
#'   \code{FILE_PATH} e \code{SOURCE_FILE}.
#'
#' @seealso \code{\link{ExtractSourceDataFile}}, \code{\link{LoadSourceDataLayout}}
#'
#' @references
#' zip: Cross-Platform zip Compression. \url{https://r-lib.github.io/zip/}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' sourceLayoutFile <- ExtractSourceLayoutFile(ingestManifest = ingestManifest)
#' }
#'
#' @export
ExtractSourceLayoutFile <- function(ingestManifest){

  ## Prepara a pasta de extracao no store do pipeline
  LoggerPipelineBlock("Prepara a pasta de extracao no store do pipeline")

  # Pasta dos arquivos extraidos, removida pela DropWorkTables na Conclusion
  pathExtract <- file.path(tar_path_store(), "extracted_txt")

  # Cria a pasta quando ainda nao existe
  dir.create(
    path = pathExtract,
    recursive = TRUE,
    showWarnings = FALSE
  )

  ## Extrai do ZIP o layout da tabela
  LoggerPipelineBlock("Extrai do ZIP o layout da tabela")

  # Extrai o layout conferido na Verification; no reprocesso, sobrescreve o arquivo existente
  unzip(
    zipfile = ingestManifest$SOURCE_ZIP,
    files = ingestManifest$LAYOUT_ENTRY,
    overwrite = TRUE,
    exdir = pathExtract
  )

  # Caminho do layout extraido
  sourceLayoutPath <- file.path(pathExtract, ingestManifest$LAYOUT_ENTRY)

  ## Descreve o layout extraido
  LoggerPipelineBlock("Descreve o layout extraido")

  # Chave da carga e descricao do layout
  sourceLayoutFile <- tibble(
    TABLE_CODE = ingestManifest$TABLE_CODE,
    DATA_REFERENCIA = ingestManifest$DATA_REFERENCIA,
    FILE_PATH = sourceLayoutPath,
    SOURCE_FILE = ingestManifest$LAYOUT_ENTRY
  )

  # Retorna a chave da carga e a descricao do layout
  return(sourceLayoutFile)
}
####
## Fim
#
