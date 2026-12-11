ConfigLoad <- function(configList, configNamespace = "default"){

  ## Lista sem nomes nao tem chaves: nada e gravado
  if(is.null(names(configList))){
    return(invisible(configList))
  }

  ## Grava cada no do primeiro nivel da lista como uma chave, pelo ConfigSet
  walk2(
    .x              = names(configList),
    .y              = configList,
    .f              = ConfigSet,
    configNamespace = configNamespace
  )

  # Retorna a lista recebida
  return(invisible(configList))
}
####
## Fim
#
