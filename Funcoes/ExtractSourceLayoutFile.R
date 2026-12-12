ExtractSourceLayoutFile <- function(ingestionContext){

  ## Extrai do ZIP o layout da tabela

  # Padrao do nome do layout: inicia pelo codigo da tabela e contem a palavra layout
  layoutPattern <- paste0("^", ingestionContext$TABLE_CODE, ".*layout")

  # Caminho do layout extraido na pasta do evento
  sourceLayoutFile <- ExtractZipEntry(
    zipPath = ingestionContext$SOURCE_ZIP,
    entryPattern = layoutPattern,
    pathExtract = ingestionContext$PATH_EXTRACT
  )

  # Retorna o caminho do layout extraido
  return(sourceLayoutFile)
}
####
## Fim
#
