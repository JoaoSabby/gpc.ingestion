ExtractZipEntry <- function(zipPath, entryPattern, pathExtract){

  ## Confere a existencia do ZIP
  if(!file.exists(zipPath)){
    cli_abort("ZIP inexistente: {.path {zipPath}}.", call = caller_env())
  }

  ## Localiza o unico arquivo compativel com o padrao

  # Arquivos contidos no ZIP
  zipEntries <- zip_list(zipPath)$filename

  # Arquivos cujo nome casa com o padrao
  isMatched <- str_detect(
    string  = basename(zipEntries),
    pattern = regex(entryPattern, ignore_case = TRUE)
  )

  # Arquivo compativel com o padrao
  matchedEntries <- zipEntries[isMatched]

  # Nome do ZIP, exibido na mensagem de erro
  zipName <- basename(zipPath)

  # Quantidade de arquivos encontrados
  matchedCount <- length(matchedEntries)

  # Interrompe quando nao ha exatamente um arquivo
  if(matchedCount != 1L){
    cli_abort(
      "Esperado 1 arquivo {.val {entryPattern}} em {.file {zipName}}; encontrados {matchedCount}.",
      call = caller_env()
    )
  }

  ## Extrai o arquivo sem a estrutura de pastas do ZIP

  # Garante a pasta de extracao
  dir.create(
    path         = pathExtract,
    recursive    = TRUE,
    showWarnings = FALSE
  )

  # Extrai o arquivo
  unzip(
    zipfile   = zipPath,
    files     = matchedEntries,
    exdir     = pathExtract,
    junkpaths = TRUE
  )

  # Caminho do arquivo extraido
  extractedFile <- file.path(pathExtract, basename(matchedEntries))

  # Retorna o caminho do arquivo extraido
  return(extractedFile)
}
####
## Fim
#
