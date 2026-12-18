#' @title Conferir que o ZIP não foi entregue em outro mês
#'
#' @usage
#' CheckSourceZipHash(ingestManifest)
#'
#' @description
#' Primeiro nó da fase Acquisition. Calcula o SHA-256 do ZIP de origem e, no modo APPEND,
#' interrompe quando o mesmo ZIP já foi entregue em outro mês da mesma tabela.
#'
#' @details
#' O hash é calculado sobre o arquivo inteiro por \code{\link{FileSha256}}, sem
#' descompactar. A procura é feita na `DI_INGEST_MANIFEST` pelos manifestos finais
#' (`CONCLUDED` ou `REGISTERED`) da tabela, com o mesmo `ZIP_SHA256` e `DATA_REFERENCIA`
#' diferente do mês da carga. Como o manifesto do mês já está aberto em `STARTED`, a falha
#' fica registrada nele. No modo MERGE a conferência não se aplica: o arquivo repetido é
#' tratado pela \code{\link{ExtractSourceDataFile}}.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(CheckSourceZipHash, code = FALSE), "CheckSourceZipHash")`
#'
#' @param ingestManifest `tibble` devolvido por \code{\link{CreateManifest}}, com
#'   `TABLE_NAME`, `DATA_REFERENCIA`, `LOAD_MODE` e `SOURCE_ZIP`.
#'
#' @return `ingestManifest` acrescido de `ZIP_SHA256` (texto hexadecimal de 64
#'   caracteres).
#'
#' @seealso \code{\link{CreateManifest}}, \code{\link{ExtractSourceDataFile}},
#'   \code{\link{FileSha256}}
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
#' sourceZipHash <- CheckSourceZipHash(ingestManifest = ingestManifest)
#' }
#'
#' @export
CheckSourceZipHash <- function(ingestManifest){

  ## Calcula o hash SHA-256 do ZIP inteiro, sem descompactar
  LoggerPipelineBlock("Calcula o hash SHA-256 do ZIP inteiro, sem descompactar")
  zipSha256 <- FileSha256(ingestManifest$SOURCE_ZIP)

  ## Confere que o ZIP nao foi entregue em outro mes da tabela
  LoggerPipelineBlock("Confere que o ZIP nao foi entregue em outro mes da tabela")

  # Entregas de outros meses da tabela com o mesmo ZIP; fora do APPEND, nenhuma
  deliveryCount <- 0L

  # No APPEND, conta as entregas finais de outros meses da tabela com o mesmo hash
  if(ingestManifest$LOAD_MODE == "APPEND"){
    deliveryCount <- Db("DI_INGEST_MANIFEST", exibirTabela = FALSE) |>
      filter(
        TABLE_NAME == !!ingestManifest$TABLE_NAME,
        ZIP_SHA256 == !!zipSha256,
        DATA_REFERENCIA != !!ingestManifest$DATA_REFERENCIA,
        INGEST_PHASE %in% c("CONCLUDED", "REGISTERED")
      ) |>
      count() |>
      DbPull("n")
  }

  # Nome do ZIP para a mensagem
  zipName <- basename(ingestManifest$SOURCE_ZIP)

  # Interrompe quando o mesmo ZIP ja foi entregue em outro mes
  if(deliveryCount > 0L){
    cli_abort("ZIP {.file {zipName}} já entregue em outro mês (SHA-256 {zipSha256}).")
  }

  ## Registra o hash conferido no log do pipeline
  LoggerPipelineBlock(
    blockDescription = "Registra o hash conferido no log do pipeline",
    SOURCE_ZIP = ingestManifest$SOURCE_ZIP,
    ZIP_SHA256 = zipSha256
  )

  ## Monta o manifesto da entrega com o hash conferido do ZIP
  LoggerPipelineBlock("Monta o manifesto da entrega com o hash conferido do ZIP")
  sourceZipHash <- ingestManifest |>
    mutate(ZIP_SHA256 = zipSha256)

  # Retorna o manifesto da entrega com o hash do ZIP
  return(sourceZipHash)
}
####
## Fim
#
