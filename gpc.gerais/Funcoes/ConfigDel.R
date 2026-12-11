ConfigDel <- function(configKey){

  ## Normaliza a chave para snake_case
  configKey <- ConfigNormalizeName(configName = configKey)

  # Chave invalida nao existe no armazenamento: nada a apagar
  if(is.na(configKey)){
    return(invisible(NULL))
  }

  ## Apaga a chave no armazenamento da configuracao
  ConfigStoreRemove(configKey = configKey)

  # Retorna sem valor
  return(invisible(NULL))
}
####
## Fim
#
