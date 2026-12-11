ConfigReset <- function(){

  ## Apaga todas as chaves do armazenamento da configuracao
  ConfigStoreReset()

  # Retorna sem valor; toda chave passa a devolver NULL
  return(invisible(NULL))
}
####
## Fim
#
