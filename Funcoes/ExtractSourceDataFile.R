ExtractSourceDataFile <- function(sourceZip){

  ## Le a tabela do mes gravada pela IngestCurrent
  ingestionTable <- ConfigGet("ingestion_table")

  ## Extrai do ZIP o arquivo de dados da tabela

  # Padrao do nome do arquivo de dados: codigo da tabela com extensao txt
  dataPattern <- paste0("^", ingestionTable$TABLE_CODE, "\\.txt$")

  # Caminho do arquivo extraido na pasta extract do store
  sourceDataPath <- ExtractZipEntry(
    zipPath      = sourceZip$SOURCE_ZIP,
    entryPattern = dataPattern,
    pathExtract  = file.path(tar_path_store(), "extract")
  )

  # Nome do arquivo extraido
  sourceFileName <- basename(sourceDataPath)

  # Hash SHA-256 do arquivo extraido
  fileSha256 <- FileSha256(sourceDataPath)

  ## APPEND: o mesmo arquivo ja carregado em outro mes e erro

  # Modo de carga por mes de referencia
  isAppend <- identical(ingestionTable$LOAD_MODE, "APPEND")

  # Cargas de outros meses da tabela com o mesmo arquivo; fora do APPEND, nenhuma
  loadedCount <- 0

  # No APPEND, conta os manifestos de outros meses com o mesmo hash
  if(isAppend){
    loadedCount <- Db("DI_INGEST_MANIFEST", exibirTabela = FALSE) |>
      filter(
        TABLE_CODE == !!ingestionTable$TABLE_CODE,
        FILE_SHA256 == !!fileSha256,
        DATA_REFERENCIA != !!as_date(ingestionTable$DATA_REFERENCIA)
      ) |>
      count() |>
      pull(n) |>
      as.numeric()
  }

  # Interrompe quando o arquivo ja foi carregado em outro mes
  if(loadedCount > 0){
    cli_abort(
      "Arquivo {.file {sourceFileName}} já carregado em outro mês (SHA-256 {fileSha256})."
    )
  }

  ## Descreve o arquivo extraido e o ZIP de origem, para o manifesto
  sourceDataFile <- list(
    FILE_PATH       = sourceDataPath,
    SOURCE_ZIP      = sourceZip$SOURCE_ZIP,
    ZIP_SHA256      = sourceZip$ZIP_SHA256,
    SOURCE_FILE     = sourceFileName,
    FILE_SHA256     = fileSha256,
    FILE_SIZE_BYTES = as.numeric(file.size(sourceDataPath))
  )

  # Retorna a descricao do arquivo de dados
  return(sourceDataFile)
}
####
## Fim
#
