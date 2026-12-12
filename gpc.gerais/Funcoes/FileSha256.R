FileSha256 <- function(filePath){

  ## Valida o caminho do arquivo
  if(!is_string(filePath) || !file.exists(filePath)){
    cli_abort("Arquivo inexistente: {.path {filePath}}.", call = caller_env())
  }

  ## Calcula o resumo lendo o arquivo em fluxo
  fileHash <- digest(
    file = filePath,
    algo = "sha256"
  )

  # Retorna o SHA-256 do arquivo
  return(fileHash)
}
####
## Fim
#
