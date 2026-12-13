ExtractSourceLayoutFile <- function(sourceBatch){

  ## Extrai do ZIP o layout da tabela

  # Pasta de extracao no store
  pathExtract <- file.path(tar_path_store(), "extract")

  # Extrai o layout conferido na Verification
  unzip(
    zipfile = sourceBatch$SOURCE_ZIP,
    files   = sourceBatch$LAYOUT_ENTRY,
    exdir   = pathExtract
  )

  ## Descreve o layout extraido
  sourceLayoutFile <- tibble(
    FILE_PATH   = file.path(pathExtract, sourceBatch$LAYOUT_ENTRY),
    SOURCE_FILE = sourceBatch$LAYOUT_ENTRY
  )

  # Retorna a descricao do layout extraido
  return(sourceLayoutFile)
}
####
## Fim
#
