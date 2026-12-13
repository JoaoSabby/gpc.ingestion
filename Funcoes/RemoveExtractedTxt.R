RemoveExtractedTxt <- function(sourceDataLayout, rawBatch){

  ## Remove a pasta dos arquivos extraidos do ZIP, ja lidos pelos nos anteriores

  # Pasta dos arquivos extraidos no store do pipeline
  pathExtract <- file.path(tar_path_store(), "extracted_txt")

  # Remove a pasta e os dois TXT
  unlink(
    x         = pathExtract,
    recursive = TRUE
  )

  ## Monta o registro da remocao: chave da carga e pasta removida
  extractedTxt <- tibble(
    TABLE_CODE         = rawBatch$TABLE_CODE,
    DATA_REFERENCIA    = rawBatch$DATA_REFERENCIA,
    EXTRACTED_TXT_PATH = pathExtract
  )

  # Retorna a chave da carga e a pasta removida
  return(extractedTxt)
}
####
## Fim
#
