ConfigGet <- function(configKey, configNamespace = "default"){

  ## Normaliza chave e espaco de nomes para snake_case
  configNames <- map_chr(
    .x = list(configKey, configNamespace),
    .f = ConfigNormalizeName
  )

  # Nome invalido nao existe no armazenamento e devolve NULL, como chave inexistente
  if(anyNA(configNames)){
    return(NULL)
  }

  ## Le o valor no armazenamento da configuracao
  configValue <- ConfigStoreRead(
    configKey       = configNames[[1L]],
    configNamespace = configNames[[2L]]
  )

  # Retorna o valor da chave; chave inexistente devolve NULL
  return(configValue)
}
####
## Fim
#
