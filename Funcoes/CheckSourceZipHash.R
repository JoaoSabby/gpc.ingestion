CheckSourceZipHash <- function(sourceBatch){

  ## Calcula o hash SHA-256 do ZIP inteiro, sem descompactar
  zipSha256 <- FileSha256(sourceBatch$SOURCE_ZIP)

  ## Confere que o ZIP nao foi entregue em outro mes da tabela

  # Modo de carga por mes de referencia
  isAppend <- (sourceBatch$LOAD_MODE == "APPEND")

  # Entregas de outros meses da tabela com o mesmo ZIP; fora do APPEND, nenhuma
  deliveryCount <- 0L

  # No APPEND, conta os manifestos de outros meses da tabela com o mesmo hash
  if(isAppend){
    deliveryCount <- Db("DI_INGEST_MANIFEST", exibirTabela = FALSE) |>
      filter(
        TABLE_CODE == !!sourceBatch$TABLE_CODE,
        ZIP_SHA256 == !!zipSha256,
        DATA_REFERENCIA != !!sourceBatch$DATA_REFERENCIA
      ) |>
      count() |>
      pull(n)
  }

  # Nome do ZIP para a mensagem
  zipName <- basename(sourceBatch$SOURCE_ZIP)

  # Interrompe quando o mesmo ZIP ja foi entregue em outro mes
  if(deliveryCount > 0L){
    cli_abort("ZIP {.file {zipName}} já entregue em outro mês (SHA-256 {zipSha256}).")
  }

  ## Registra o hash conferido no log do pipeline
  log_info(
    SOURCE_ZIP = sourceBatch$SOURCE_ZIP,
    ZIP_SHA256 = zipSha256
  )

  ## Monta o hash conferido do ZIP
  sourceZipHash <- tibble(ZIP_SHA256 = zipSha256)

  # Retorna o hash SHA-256 do ZIP
  return(sourceZipHash)
}
####
## Fim
#
