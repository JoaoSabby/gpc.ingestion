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
