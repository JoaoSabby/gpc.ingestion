#' @title Calcular o SHA-256 de um arquivo
#'
#' @usage
#' FileSha256(filePath)
#'
#' @description
#' Calcula o resumo SHA-256 de um arquivo, lido em fluxo, para identificar o arquivo de
#' origem e detectar entrega repetida.
#'
#' @details
#' O caminho deve ser um texto de um arquivo existente; caso contrário, a função
#' interrompe com \code{cli_abort()}. O cálculo usa \code{digest()} com \code{algo =
#' "sha256"}.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(FileSha256, code = FALSE), "FileSha256")`
#'
#' @param filePath Texto com o caminho do arquivo.
#'
#' @return Texto com os 64 dígitos hexadecimais do SHA-256.
#'
#' @seealso \code{\link{CheckSourceZipHash}}, \code{\link{ExtractSourceDataFile}}
#'
#' @references
#' NIST (2015). FIPS PUB 180-4: Secure Hash Standard (SHS).
#' \url{https://doi.org/10.6028/NIST.FIPS.180-4}
#'
#' digest: Create Compact Hash Digests of R Objects.
#' \url{https://cran.r-project.org/package=digest}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' fileHash <- FileSha256(filePath = "/dados/entrada/tstv01_20261201.zip")
#' }
#'
#' @export
FileSha256 <- function(filePath){

  ## Valida o caminho do arquivo

  # Caminho informado como texto de um arquivo existente
  isExistingFile <- is_string(filePath) && file.exists(filePath)

  # Interrompe quando o arquivo nao existe
  if(!isExistingFile){
    cli_abort("Arquivo inexistente: {.path {filePath}}.", call = caller_env())
  }

  ## Calcula o resumo lendo o arquivo em fluxo
  fileHash <- digest(
    file = filePath,
    algo = "sha256"
  )

  # Retorna o SHA-256 do arquivo
  return(fileHash)
}
####
## Fim
#
