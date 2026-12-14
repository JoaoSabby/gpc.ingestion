#' @title Extrair do ZIP o arquivo de dados da tabela
#'
#' @usage
#' ExtractSourceDataFile(workSchema)
#'
#' @description
#' Extrai do ZIP de origem o TXT de dados da tabela para a pasta \code{extracted_txt}
#' do store e devolve sua descrição, com tamanho e SHA-256.
#'
#' @details
#' A pasta \code{<store>/extracted_txt} é o único local autorizado para a extração e é
#' removida pela \code{\link{DropWorkTables}} na Conclusion. No reprocesso, o arquivo
#' existente é sobrescrito. O tamanho é lido em bytes como \code{integer64}, e o hash,
#' calculado por \code{\link{FileSha256}}, identifica o arquivo no manifesto.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(ExtractSourceDataFile, code = FALSE), "ExtractSourceDataFile")`
#'
#' @param workSchema \code{tibble} devolvido por \code{\link{CreateWorkSchema}}, com
#'   \code{SOURCE_ZIP} e \code{DATA_ENTRY}.
#'
#' @return \code{tibble} de uma linha com \code{TABLE_CODE}, \code{DATA_REFERENCIA},
#'   \code{FILE_PATH}, \code{SOURCE_FILE}, \code{FILE_SHA256} e \code{FILE_SIZE_BYTES}
#'   (\code{integer64}).
#'
#' @seealso \code{\link{ExtractSourceLayoutFile}}, \code{\link{CreateManifest}},
#'   \code{\link{LoadSourceData}}
#'
#' @references
#' zip: Cross-Platform zip Compression. \url{https://r-lib.github.io/zip/}
#'
#' NIST (2015). FIPS PUB 180-4: Secure Hash Standard (SHS).
#' \url{https://doi.org/10.6028/NIST.FIPS.180-4}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' sourceDataFile <- ExtractSourceDataFile(workSchema = workSchema)
#' }
#'
#' @export
ExtractSourceDataFile <- function(workSchema){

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

  ## Extrai do ZIP o arquivo de dados da tabela
  LoggerPipelineBlock("Extrai do ZIP o arquivo de dados da tabela")

  # Extrai o TXT conferido na Verification; no reprocesso, sobrescreve o arquivo existente
  unzip(
    zipfile = workSchema$SOURCE_ZIP,
    files = workSchema$DATA_ENTRY,
    overwrite = TRUE,
    exdir = pathExtract
  )

  # Caminho do arquivo extraido
  sourceDataPath <- file.path(pathExtract, workSchema$DATA_ENTRY)

  ## Descreve o arquivo extraido, para o manifesto
  LoggerPipelineBlock("Descreve o arquivo extraido, para o manifesto")

  # Tamanho do arquivo em bytes, em inteiro de 64 bits
  fileSizeBytes <- as.integer64(file.size(sourceDataPath))

  # Chave da carga e descricao do arquivo de dados
  sourceDataFile <- tibble(
    TABLE_CODE = workSchema$TABLE_CODE,
    DATA_REFERENCIA = workSchema$DATA_REFERENCIA,
    FILE_PATH = sourceDataPath,
    SOURCE_FILE = workSchema$DATA_ENTRY,
    FILE_SHA256 = FileSha256(sourceDataPath),
    FILE_SIZE_BYTES = fileSizeBytes
  )

  # Retorna a chave da carga e a descricao do arquivo de dados
  return(sourceDataFile)
}
####
## Fim
#
