#' @title Montar o nome do ZIP mensal de um lote
#'
#' @usage
#' IngestionNameZipFile(batchNum, dataReferencia)
#'
#' @description
#' Monta o nome do arquivo ZIP de entrada no padrão `bdqvNN_YYYYMM01.zip`.
#'
#' @param batchNum Inteiro (ou vetor de inteiros) com o lote: `1` ou `2`.
#' @param dataReferencia Objeto `Date` de comprimento 1 com o primeiro dia do mês.
#'
#' @details
#' É a única regra de nome dos ZIPs no projeto; todas as funções que procuram, extraem ou
#' arquivam os ZIPs usam esta função. Vetorizada em `batchNum`.
#'
#' @section Fluxo lógico:
#' 1. Valida o lote e a data.
#' 1. Formata o nome com o lote em dois dígitos e a data em `YYYYMMDD`.
#'
#' @section Estrutura da função:
#' `r flow_embed(
#'   flow_view(IngestionNameZipFile, prefix = "#", code = FALSE, narrow = TRUE),
#'   "IngestionNameZipFile_fluxo"
#' )`
#'
#' @section Funções chamadas:
#' `r flow_embed(
#'   flow_view_deps(
#'     IngestionNameZipFile, max_depth = 2, show_imports = "packages", lines = FALSE
#'   ),
#'   "IngestionNameZipFile_dependencias"
#' )`
#'
#' @returns Vetor de caracteres com um nome de arquivo por lote.
#'
#' @examples
#' IngestionNameZipFile(1:2, as.Date("2026-09-01"))
#'
#' @seealso \code{\link{IngestionFindReferenceDate}}, \code{\link{IngestionExtractTxt}}
#'
#' @references
#' Plano de produção, seção 4 (estrutura e caminhos).
#'
#' @importFrom cli cli_abort
#' @export
IngestionNameZipFile <- function(batchNum, dataReferencia) {

  # Valida o lote e a data do mes
  if (!all(batchNum %in% 1:2)) {
    cli::cli_abort("{.arg batchNum} deve ser 1 ou 2.")
  }
  if (!inherits(dataReferencia, "Date") || length(dataReferencia) != 1L) {
    cli::cli_abort("{.arg dataReferencia} deve ser uma data.")
  }

  # Nome no padrao bdqvNN_YYYYMM01.zip
  sprintf("bdqv%02d_%s.zip", as.integer(batchNum), format(dataReferencia, "%Y%m%d"))
}
####
## Fim
#
