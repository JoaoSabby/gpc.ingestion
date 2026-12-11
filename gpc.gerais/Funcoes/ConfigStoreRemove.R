ConfigStoreRemove <- function(configKey, configNamespace){

  ## Garante a tabela da configuracao
  DuckdbExecute(TemplateRead(fileTemplate = "duckdb_create_CONFIG_STORE.sql"))

  ## Apaga a chave
  DuckdbExecute(TemplateRender(
    fileTemplate = "duckdb_delete_CONFIG_STORE.sql",
    tagsTemplate = list(
      tag_config_namespace = configNamespace,
      tag_config_key       = configKey
    )
  ))

  # Retorna sem valor
  return(invisible(NULL))
}
####
## Fim
#
