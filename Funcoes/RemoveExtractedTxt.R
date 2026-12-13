RemoveExtractedTxt <- function(sourceDataLayout, rawTable){

  ## Remove a pasta dos arquivos extraidos do ZIP, ja lidos pelos nos anteriores

  # Pasta dos arquivos extraidos no store do pipeline
  pathExtract <- file.path(tar_path_store(), "extracted_txt")

  # Remove a pasta e os dois TXT
  unlink(
    x = pathExtract,
    recursive = TRUE
  )

  # Pasta ainda presente depois da remocao
  isExtractLeft <- dir.exists(pathExtract)

  # Interrompe quando a pasta dos TXT extraidos nao foi removida
  if(isExtractLeft){
    cli_abort("Pasta dos TXT extraídos não removida: {.path {pathExtract}}.")
  }

  ## Monta o registro da remocao: chave da carga e pasta removida
  extractedTxt <- tibble(
    TABLE_CODE = rawTable$TABLE_CODE,
    DATA_REFERENCIA = rawTable$DATA_REFERENCIA,
    EXTRACTED_TXT_PATH = pathExtract
  )

  # Retorna a chave da carga e a pasta removida
  return(extractedTxt)
}
####
## Fim
#
