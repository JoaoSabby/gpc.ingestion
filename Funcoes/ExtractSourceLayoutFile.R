ExtractSourceLayoutFile <- function(ingestManifest){

  ## Prepara a pasta de extracao no store do pipeline

  # Pasta dos arquivos extraidos, removida pela DropWorkTables na Conclusion
  pathExtract <- file.path(tar_path_store(), "extracted_txt")

  # Cria a pasta quando ainda nao existe
  dir.create(
    path = pathExtract,
    recursive = TRUE,
    showWarnings = FALSE
  )

  ## Extrai do ZIP o layout da tabela

  # Extrai o layout conferido na Verification; no reprocesso, sobrescreve o arquivo existente
  unzip(
    zipfile = ingestManifest$SOURCE_ZIP,
    files = ingestManifest$LAYOUT_ENTRY,
    overwrite = TRUE,
    exdir = pathExtract
  )

  # Caminho do layout extraido
  sourceLayoutPath <- file.path(pathExtract, ingestManifest$LAYOUT_ENTRY)

  ## Descreve o layout extraido

  # Chave da carga e descricao do layout
  sourceLayoutFile <- tibble(
    TABLE_CODE = ingestManifest$TABLE_CODE,
    DATA_REFERENCIA = ingestManifest$DATA_REFERENCIA,
    FILE_PATH = sourceLayoutPath,
    SOURCE_FILE = ingestManifest$LAYOUT_ENTRY
  )

  # Retorna a chave da carga e a descricao do layout
  return(sourceLayoutFile)
}
####
## Fim
#
