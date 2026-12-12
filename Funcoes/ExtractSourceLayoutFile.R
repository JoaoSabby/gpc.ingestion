ExtractSourceLayoutFile <- function(sourceZip){

  ## Le a tabela do mes gravada pela IngestCurrent
  ingestionTable <- ConfigGet("ingestion_table")

  ## Extrai do ZIP o layout da tabela

  # Padrao do nome do layout: inicia pelo codigo da tabela e contem a palavra layout
  layoutPattern <- paste0("^", ingestionTable$TABLE_CODE, ".*layout")

  # Caminho do layout extraido na pasta extract do store
  sourceLayoutFile <- ExtractZipEntry(
    zipPath      = sourceZip$SOURCE_ZIP,
    entryPattern = layoutPattern,
    pathExtract  = file.path(tar_path_store(), "extract")
  )

  # Retorna o caminho do layout extraido
  return(sourceLayoutFile)
}
####
## Fim
#
