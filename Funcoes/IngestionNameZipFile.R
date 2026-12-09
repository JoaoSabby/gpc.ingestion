#' @title Montar o nome do ZIP mensal de um lote
#'
#' @usage
#' IngestionNameZipFile(batchNum, dataReferencia)
#'
#' @description
#' `r lifecycle::badge("homologado")`
#'
#' Monta o nome do arquivo ZIP de entrada no padrão `bdqvNN_YYYYMM01.zip`.
#'
#' @details
#' É a única regra de nome dos ZIPs no projeto; todas as funções que procuram, extraem ou
#' arquivam os ZIPs usam esta função. Vetorizada em `batchNum`.
#'
#' @section Estrutura da Função:
#' `r flow_embed(flow_view(IngestionNameZipFile, prefix = "##", code = FALSE,
#'   narrow = TRUE), "IngestionNameZipFile_fluxo")`
#'
#' @section Funções Chamadas:
#' `r flow_embed(flow_view_deps(IngestionNameZipFile, max_depth = 2,
#'   show_imports = "packages", lines = FALSE), "IngestionNameZipFile_dependencias")`
#'
#' @section Ciclo de Vida:
#' Função em estágio homologado.
#'
#' @param batchNum Inteiro (ou vetor de inteiros) com o lote: `1` ou `2`.
#' @param dataReferencia Objeto `Date` de comprimento 1 com o primeiro dia do mês.
#'
#' @returns Vetor de caracteres com um nome de arquivo por lote.
#'
#' @family Ingestion
#'
#' @seealso \code{\link{IngestionFindReferenceDate}}, \code{\link{IngestionExtractTxt}}
#'
#' @references
#' Plano de produção, seção 4 (estrutura e caminhos).
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' IngestionNameZipFile(1:2, as.Date("2026-09-01"))
#'
#' @importFrom cli cli_abort
#'
#' @export
IngestionNameZipFile <- function(batchNum, dataReferencia){

  ## Valida o lote e a data do mes
  if(!all(batchNum %in% 1:2)){
    cli::cli_abort("{.arg batchNum} deve ser 1 ou 2.")
  }
  if(!inherits(dataReferencia, "Date") || length(dataReferencia) != 1L){
    cli::cli_abort("{.arg dataReferencia} deve ser uma data.")
  }

  ## Nome no padrao bdqvNN_YYYYMM01.zip
  sprintf("bdqv%02d_%s.zip", as.integer(batchNum), format(dataReferencia, "%Y%m%d"))
}
####
## Fim
#
