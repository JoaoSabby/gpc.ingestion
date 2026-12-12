HashSourceZip <- function(){

  ## Le a tabela do mes gravada pela IngestCurrent
  ingestionTable <- ConfigGet("ingestion_table")

  # Caminho do ZIP da tabela
  zipPath <- ingestionTable$SOURCE_ZIP

  # Interrompe quando o ZIP nao esta na entrada
  if(!file.exists(zipPath)){
    cli_abort("ZIP inexistente: {.path {zipPath}}.")
  }

  ## Descreve o ZIP com o hash SHA-256 do arquivo inteiro
  sourceZip <- list(
    SOURCE_ZIP = zipPath,
    ZIP_SHA256 = FileSha256(zipPath)
  )

  # Retorna o caminho e o hash do ZIP
  return(sourceZip)
}
####
## Fim
#
