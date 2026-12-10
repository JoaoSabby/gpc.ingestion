ExtractSourceLayoutFile <- function(ingestionContext){

  ## Extrai o layout: nome iniciado pelo codigo da tabela e contendo layout
  ExtractZipEntry(
    zipPath = ingestionContext$SOURCE_ZIP,
    entryPattern = sprintf("^%s.*layout", ingestionContext$TABLE_CODE),
    pathExtract = ingestionContext$PATH_EXTRACT
  )
}
####
## Fim
#
