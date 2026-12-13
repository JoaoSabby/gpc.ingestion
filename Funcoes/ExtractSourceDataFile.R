ExtractSourceDataFile <- function(sourceBatch){

  ## Prepara a pasta de extracao no store do pipeline

  # Pasta dos arquivos extraidos, removida depois dos nos que leem os dois TXT
  pathExtract <- file.path(tar_path_store(), "extracted_txt")

  # Cria a pasta quando ainda nao existe
  dir.create(
    path         = pathExtract,
    recursive    = TRUE,
    showWarnings = FALSE
  )

  ## Extrai do ZIP o arquivo de dados da tabela

  # Extrai o TXT conferido na Verification; no reprocesso, sobrescreve o arquivo existente
  unzip(
    zipfile   = sourceBatch$SOURCE_ZIP,
    files     = sourceBatch$DATA_ENTRY,
    overwrite = TRUE,
    exdir     = pathExtract
  )

  # Caminho do arquivo extraido
  sourceDataPath <- file.path(pathExtract, sourceBatch$DATA_ENTRY)

  ## Descreve o arquivo extraido, para o manifesto

  # Tamanho do arquivo em bytes, em inteiro de 64 bits
  fileSizeBytes <- as.integer64(file.size(sourceDataPath))

  # Chave da carga e descricao do arquivo de dados
  sourceDataFile <- tibble(
    TABLE_CODE      = sourceBatch$TABLE_CODE,
    DATA_REFERENCIA = sourceBatch$DATA_REFERENCIA,
    FILE_PATH       = sourceDataPath,
    SOURCE_FILE     = sourceBatch$DATA_ENTRY,
    FILE_SHA256     = FileSha256(sourceDataPath),
    FILE_SIZE_BYTES = fileSizeBytes
  )

  # Retorna a chave da carga e a descricao do arquivo de dados
  return(sourceDataFile)
}
####
## Fim
#
