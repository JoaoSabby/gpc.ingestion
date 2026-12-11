ConfigDel <- function(configKey, configNamespace = "default"){

  ## Normaliza chave e espaco de nomes para snake_case
  configNames <- map_chr(
    .x = list(configKey, configNamespace),
    .f = ConfigNormalizeName
  )

  # Nome invalido nao existe no armazenamento: nada a apagar
  if(anyNA(configNames)){
    return(invisible(NULL))
  }

  ## Apaga a chave no armazenamento da configuracao
  ConfigStoreRemove(
    configKey       = configNames[[1L]],
    configNamespace = configNames[[2L]]
  )

  # Retorna sem valor
  return(invisible(NULL))
}
####
## Fim
#
