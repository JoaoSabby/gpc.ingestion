ConfigSet <- function(configKey, configValue){

  ## Valor NULL nao grava: a chave e apagada, pois o que nao esta gravado e NULL
  if(is.null(configValue)){
    return(ConfigDel(configKey = configKey))
  }

  ## Normaliza a chave para snake_case
  configKey <- ConfigNormalizeName(configName = configKey)

  # Chave invalida nao grava nada e devolve NULL
  if(is.na(configKey)){
    return(invisible(NULL))
  }

  ## Grava o valor no armazenamento da configuracao
  ConfigStoreWrite(
    configKey   = configKey,
    configValue = configValue
  )

  # Retorna o valor gravado
  return(invisible(configValue))
}
####
## Fim
#
