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
#' interrompe com \code{cli_abort()}. O cálculo usa \code{openssl dgst -sha256} do
#' sistema, cuja implementação em assembly (AVX2) é mais rápida que a do \code{digest()}
#' em arquivos de gigabytes; o resumo é o mesmo. Saída fora do formato interrompe.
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
#' OpenSSL. openssl-dgst: perform digest operations.
#' \url{https://docs.openssl.org/3.0/man1/openssl-dgst/}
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

  ## Calcula o resumo lendo o arquivo em fluxo, pelo openssl do sistema

  # Linha de saida no formato "<resumo> *<arquivo>"
  opensslOutput <- system2(
    command = "openssl",
    args = c("dgst", "-sha256", "-r", shQuote(filePath)),
    stdout = TRUE
  )

  # Resumo: os 64 primeiros caracteres da primeira linha
  fileHash <- stri_sub(
    str = opensslOutput[1L],
    from = 1L,
    to = 64L
  )

  # Saida com resumo hexadecimal de 64 digitos
  isSha256 <- grepl(
    pattern = "^[0-9a-f]{64}$",
    x = fileHash
  )

  # Interrompe quando o openssl nao devolve o resumo
  if(!isSha256){
    cli_abort("O openssl não devolveu o SHA-256 de {.path {filePath}}.", call = caller_env())
  }

  # Retorna o SHA-256 do arquivo
  return(fileHash)
}
####
## Fim
#
