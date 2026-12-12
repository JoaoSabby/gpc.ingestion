HashSourceZip <- function(){

  ## Le a tabela do mes gravada pela IngestCurrent
  ingestionTable <- ConfigGet("ingestion_table")

  ## Descreve o ZIP com o hash SHA-256 do arquivo inteiro; ZIP ausente interrompe no calculo
  sourceZip <- list(
    SOURCE_ZIP = ingestionTable$SOURCE_ZIP,
    ZIP_SHA256 = FileSha256(ingestionTable$SOURCE_ZIP)
  )

  # Retorna o caminho e o hash do ZIP
  return(sourceZip)
}
####
## Fim
#
