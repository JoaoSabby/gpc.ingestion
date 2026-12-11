ConfigGet <- function(configKey){

  ## Normaliza a chave para snake_case
  configKey <- ConfigNormalizeName(configName = configKey)

  # Chave invalida nao existe no armazenamento e devolve NULL
  if(is.na(configKey)){
    return(NULL)
  }

  ## Le o valor no armazenamento da configuracao
  configValue <- ConfigStoreRead(configKey = configKey)

  # Retorna o valor da chave; chave inexistente devolve NULL
  return(configValue)
}
####
## Fim
#
