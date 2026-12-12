ExtractSourceDataFile <- function(ingestionContext){

  ## Extrai do ZIP o arquivo de dados da tabela

  # Padrao do nome do arquivo de dados: codigo da tabela com extensao txt
  dataPattern <- paste0("^", ingestionContext$TABLE_CODE, "\\.txt$")

  # Caminho do arquivo extraido na pasta do evento
  sourceDataPath <- ExtractZipEntry(
    zipPath = ingestionContext$SOURCE_ZIP,
    entryPattern = dataPattern,
    pathExtract = ingestionContext$PATH_EXTRACT
  )

  # Nome do arquivo extraido
  sourceFileName <- basename(sourceDataPath)

  # Hash SHA-256 do arquivo extraido
  fileSha256 <- FileSha256(sourceDataPath)

  ## APPEND: o mesmo arquivo ja carregado em outro mes e erro

  # Modo de carga por mes de referencia
  isAppend <- identical(ingestionContext$LOAD_MODE, "APPEND")

  # Cargas de outros meses da tabela com o mesmo arquivo
  nLoaded <- 0
  if(isAppend){
    nLoaded <- Db("DI_LOAD_MANIFEST", exibirTabela = FALSE) |>
      filter(
        TABLE_CODE == !!ingestionContext$TABLE_CODE,
        FILE_SHA256 == !!fileSha256,
        DATA_REFERENCIA != !!as.Date(ingestionContext$DATA_REFERENCIA)
      ) |>
      count() |>
      pull(n) |>
      as.numeric()
  }

  # Interrompe quando o arquivo ja foi carregado em outro mes
  if(nLoaded > 0){
    cli_abort("Arquivo {.file {sourceFileName}} ja carregado em outro mes (SHA-256 {fileSha256}).")
  }

  ## Descreve o arquivo extraido
  sourceDataFile <- list(
    FILE_PATH = sourceDataPath,
    SOURCE_FILE = sourceFileName,
    FILE_SHA256 = fileSha256,
    FILE_SIZE_BYTES = as.numeric(file.size(sourceDataPath))
  )

  # Retorna a descricao do arquivo de dados
  return(sourceDataFile)
}
####
## Fim
#
