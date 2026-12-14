ExtractSourceLayoutFile <- function(workSchema){

  ## Prepara a pasta de extracao no store do pipeline
  LoggerPipelineBlock("Prepara a pasta de extracao no store do pipeline")

  # Pasta dos arquivos extraidos, removida pela DropWorkTables na Conclusion
  pathExtract <- file.path(tar_path_store(), "extracted_txt")

  # Cria a pasta quando ainda nao existe
  dir.create(
    path = pathExtract,
    recursive = TRUE,
    showWarnings = FALSE
  )

  ## Extrai do ZIP o layout da tabela
  LoggerPipelineBlock("Extrai do ZIP o layout da tabela")

  # Extrai o layout conferido na Verification; no reprocesso, sobrescreve o arquivo existente
  unzip(
    zipfile = workSchema$SOURCE_ZIP,
    files = workSchema$LAYOUT_ENTRY,
    overwrite = TRUE,
    exdir = pathExtract
  )

  # Caminho do layout extraido
  sourceLayoutPath <- file.path(pathExtract, workSchema$LAYOUT_ENTRY)

  ## Descreve o layout extraido
  LoggerPipelineBlock("Descreve o layout extraido")

  # Chave da carga e descricao do layout
  sourceLayoutFile <- tibble(
    TABLE_CODE = workSchema$TABLE_CODE,
    DATA_REFERENCIA = workSchema$DATA_REFERENCIA,
    FILE_PATH = sourceLayoutPath,
    SOURCE_FILE = workSchema$LAYOUT_ENTRY
  )

  # Retorna a chave da carga e a descricao do layout
  return(sourceLayoutFile)
}
####
## Fim
#
