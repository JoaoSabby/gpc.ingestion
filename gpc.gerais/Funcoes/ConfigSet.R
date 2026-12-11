ConfigSet <- function(configKey, configValue, configNamespace = "default"){

  ## Valor NULL nao grava: a chave e apagada, pois o que nao esta gravado e NULL
  if(is.null(configValue)){
    return(ConfigDel(
      configKey       = configKey,
      configNamespace = configNamespace
    ))
  }

  ## Normaliza chave e espaco de nomes para snake_case
  configNames <- map_chr(
    .x = list(configKey, configNamespace),
    .f = ConfigNormalizeName
  )

  # Nome invalido nao grava nada e devolve NULL, o valor de toda chave nao gravada
  if(anyNA(configNames)){
    return(invisible(NULL))
  }

  ## Grava o valor no armazenamento da configuracao
  ConfigStoreWrite(
    configKey       = configNames[[1L]],
    configValue     = configValue,
    configNamespace = configNames[[2L]]
  )

  # Retorna o valor gravado
  return(invisible(configValue))
}
####
## Fim
#
