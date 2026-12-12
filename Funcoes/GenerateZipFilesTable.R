GenerateZipFilesTable <- function(pipelineConfig){

  ## Lista os ZIPs da entrada no padrao de nome do projeto
  zipNames <- list.files(
    path = pipelineConfig$path_input,
    pattern = pipelineConfig$zip_name_regex
  )

  ## Extrai o lote e a data de referencia do nome de cada ZIP

  # Grupos do padrao: 1 = lote, 2 = data de referencia AAAAMMDD
  zipNameParts <- str_match(zipNames, pipelineConfig$zip_name_regex)

  # Uma linha por ZIP, com o caminho completo
  zipFilesTable <- tibble(
    BATCH_NUM = as.integer(zipNameParts[, 2L]),
    DATA_REFERENCIA = ymd(zipNameParts[, 3L]),
    SOURCE_ZIP = file.path(pipelineConfig$path_input, zipNames)
  )

  # Retorna os ZIPs da entrada com lote e data de referencia
  return(zipFilesTable)
}
####
## Fim
#
