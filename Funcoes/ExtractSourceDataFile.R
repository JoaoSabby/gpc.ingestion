ExtractSourceDataFile <- function(sourceBatch){

  ## Extrai do ZIP o arquivo de dados da tabela

  # Pasta de extracao no store
  pathExtract <- file.path(tar_path_store(), "extract")

  # Extrai o TXT conferido na Verification
  unzip(
    zipfile = sourceBatch$SOURCE_ZIP,
    files   = sourceBatch$DATA_ENTRY,
    exdir   = pathExtract
  )

  # Caminho do arquivo extraido
  sourceDataPath <- file.path(pathExtract, sourceBatch$DATA_ENTRY)

  ## Descreve o arquivo extraido, para o manifesto
  sourceDataFile <- tibble(
    FILE_PATH       = sourceDataPath,
    SOURCE_FILE     = sourceBatch$DATA_ENTRY,
    FILE_SHA256     = FileSha256(sourceDataPath),
    FILE_SIZE_BYTES = as.numeric(file.size(sourceDataPath))
  )

  # Retorna a descricao do arquivo de dados
  return(sourceDataFile)
}
####
## Fim
#
