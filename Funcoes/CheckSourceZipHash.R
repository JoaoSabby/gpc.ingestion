#' @title Conferir que o ZIP não foi entregue em outro mês
#'
#' @usage
#' CheckSourceZipHash(sourceZip)
#'
#' @description
#' Calcula o SHA-256 do ZIP de origem e, no modo APPEND, interrompe quando o mesmo ZIP
#' já foi entregue e concluído em outro mês da mesma tabela.
#'
#' @details
#' O hash é calculado sobre o arquivo inteiro por \code{\link{FileSha256}}, sem
#' descompactar. A procura é feita na `BDQ.DI_INGEST_MANIFEST` pelos manifestos
#' `CONCLUDED` da tabela, com o mesmo `ZIP_SHA256` e `DATA_REFERENCIA` diferente do mês
#' da carga. No modo MERGE a conferência não se aplica: o arquivo repetido é tratado
#' pela \code{\link{CreateManifest}}.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(CheckSourceZipHash, code = FALSE), "CheckSourceZipHash")`
#'
#' @param sourceZip `tibble` devolvido por \code{\link{CheckSourceZip}}, com
#'   `TABLE_CODE`, `DATA_REFERENCIA`, `LOAD_MODE` e `SOURCE_ZIP`.
#'
#' @return `tibble` de uma linha com `TABLE_CODE`, `DATA_REFERENCIA` e `ZIP_SHA256`
#'   (texto hexadecimal de 64 caracteres).
#'
#' @seealso \code{\link{CheckSourceZip}}, \code{\link{FileSha256}},
#'   \code{\link{DbPull}}
#'
#' @references
#' NIST (2015). FIPS PUB 180-4: Secure Hash Standard (SHS).
#' \url{https://doi.org/10.6028/NIST.FIPS.180-4}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' sourceZipHash <- CheckSourceZipHash(sourceZip = sourceZip)
#' }
#'
#' @export
CheckSourceZipHash <- function(sourceZip){

  ## Calcula o hash SHA-256 do ZIP inteiro, sem descompactar
  LoggerPipelineBlock("Calcula o hash SHA-256 do ZIP inteiro, sem descompactar")
  zipSha256 <- FileSha256(sourceZip$SOURCE_ZIP)

  ## Confere que o ZIP nao foi entregue em outro mes da tabela
  LoggerPipelineBlock("Confere que o ZIP nao foi entregue em outro mes da tabela")

  # Modo de carga por mes de referencia
  isAppend <- (sourceZip$LOAD_MODE == "APPEND")

  # Entregas de outros meses da tabela com o mesmo ZIP; fora do APPEND, nenhuma
  deliveryCount <- 0L

  # No APPEND, conta as entregas concluidas de outros meses da tabela com o mesmo hash
  if(isAppend){
    deliveryCount <- Db("DI_INGEST_MANIFEST", exibirTabela = FALSE) |>
      filter(
        TABLE_CODE == !!sourceZip$TABLE_CODE,
        ZIP_SHA256 == !!zipSha256,
        DATA_REFERENCIA != !!sourceZip$DATA_REFERENCIA,
        INGEST_PHASE == "CONCLUDED"
      ) |>
      count() |>
      DbPull("n")
  }

  # Nome do ZIP para a mensagem
  zipName <- basename(sourceZip$SOURCE_ZIP)

  # Interrompe quando o mesmo ZIP ja foi entregue em outro mes
  if(deliveryCount > 0L){
    cli_abort("ZIP {.file {zipName}} já entregue em outro mês (SHA-256 {zipSha256}).")
  }

  ## Registra o hash conferido no log do pipeline
  LoggerPipelineBlock(
    blockDescription = "Registra o hash conferido no log do pipeline",
    SOURCE_ZIP = sourceZip$SOURCE_ZIP,
    ZIP_SHA256 = zipSha256
  )

  ## Monta o hash conferido do ZIP: chave da carga e hash
  LoggerPipelineBlock("Monta o hash conferido do ZIP: chave da carga e hash")
  sourceZipHash <- tibble(
    TABLE_CODE = sourceZip$TABLE_CODE,
    DATA_REFERENCIA = sourceZip$DATA_REFERENCIA,
    ZIP_SHA256 = zipSha256
  )

  # Retorna a chave da carga e o hash SHA-256 do ZIP
  return(sourceZipHash)
}
####
## Fim
#
