ExtractSourceLayoutFile <- function(sourceBatch){

  ## Prepara a pasta de extracao no store do pipeline

  # Pasta dos arquivos extraidos, removida depois dos nos que leem os dois TXT
  pathExtract <- file.path(tar_path_store(), "extracted_txt")

  # Cria a pasta quando ainda nao existe
  dir.create(
    path         = pathExtract,
    recursive    = TRUE,
    showWarnings = FALSE
  )

  ## Extrai do ZIP o layout da tabela

  # Extrai o layout conferido na Verification; no reprocesso, sobrescreve o arquivo existente
  unzip(
    zipfile   = sourceBatch$SOURCE_ZIP,
    files     = sourceBatch$LAYOUT_ENTRY,
    overwrite = TRUE,
    exdir     = pathExtract
  )

  # Caminho do layout extraido
  sourceLayoutPath <- file.path(pathExtract, sourceBatch$LAYOUT_ENTRY)

  ## Descreve o layout extraido

  # Chave da carga e descricao do layout
  sourceLayoutFile <- tibble(
    TABLE_CODE      = sourceBatch$TABLE_CODE,
    DATA_REFERENCIA = sourceBatch$DATA_REFERENCIA,
    FILE_PATH       = sourceLayoutPath,
    SOURCE_FILE     = sourceBatch$LAYOUT_ENTRY
  )

  # Retorna a chave da carga e a descricao do layout
  return(sourceLayoutFile)
}
####
## Fim
#
