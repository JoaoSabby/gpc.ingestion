#' @title Calcular o SHA-256 de um arquivo
#'
#' @usage
#' FileSha256(filePath)
#'
#' @description
#' Calcula o resumo SHA-256 do conteúdo de um arquivo, lido em fluxo, sem carregar o
#' arquivo inteiro na memória.
#'
#' @param filePath Vetor de caracteres de comprimento 1 com o caminho de um arquivo
#'   existente.
#'
#' @details
#' O resumo identifica o conteúdo do arquivo independentemente do nome e permite
#' reconhecer um mesmo arquivo entregue em meses diferentes.
#'
#' @section Fluxo lógico:
#' 1. Valida que o arquivo existe.
#' 1. Calcula o SHA-256 com `digest::digest(file = ...)`.
#'
#' @section Estrutura da função:
#' `r flow_embed(
#'   flow_view(FileSha256, prefix = "#", code = FALSE, narrow = TRUE),
#'   "FileSha256_fluxo"
#' )`
#'
#' @section Funções chamadas:
#' `r flow_embed(
#'   flow_view_deps(
#'     FileSha256, max_depth = 2, show_imports = "packages", lines = FALSE
#'   ),
#'   "FileSha256_dependencias"
#' )`
#'
#' @returns Texto de 64 caracteres hexadecimais em minúsculas.
#'
#' @examples
#' \dontrun{
#' FileSha256("/tmp/tstv01.txt")
#' }
#'
#' @seealso \code{\link[digest]{digest}}
#'
#' @references
#' National Institute of Standards and Technology (2015). FIPS 180-4: Secure Hash
#' Standard. \url{https://doi.org/10.6028/NIST.FIPS.180-4}
#'
#' @importFrom cli cli_abort
#' @importFrom digest digest
#' @export
FileSha256 <- function(filePath) {

  # Valida o caminho do arquivo
  if (!is.character(filePath) || length(filePath) != 1L || !file.exists(filePath)) {
    cli::cli_abort("Arquivo inexistente: {.path {filePath}}.")
  }

  # Calcula o resumo lendo o arquivo em fluxo
  digest::digest(file = filePath, algo = "sha256")
}
####
## Fim
#
