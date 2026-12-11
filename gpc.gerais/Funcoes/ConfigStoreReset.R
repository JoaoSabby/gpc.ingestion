ConfigStoreReset <- function(){

  ## Garante a tabela da configuracao
  DuckdbExecute(TemplateRead(fileTemplate = "duckdb_create_CONFIG_STORE.sql"))

  ## Apaga todas as chaves
  DuckdbExecute(TemplateRead(fileTemplate = "duckdb_truncate_CONFIG_STORE.sql"))

  # Retorna sem valor
  return(invisible(NULL))
}
####
## Fim
#
