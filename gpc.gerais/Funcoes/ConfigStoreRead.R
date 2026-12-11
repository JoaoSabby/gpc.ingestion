ConfigStoreRead <- function(configKey, configNamespace){

  ## Garante a tabela, para que a chave de um armazenamento novo tambem devolva NULL
  DuckdbExecute(TemplateRead(fileTemplate = "duckdb_create_CONFIG_STORE.sql"))

  ## Le a linha da chave
  configRow <- tbl(DuckdbConnection(), I("im.main.CONFIG_STORE")) |>
    filter(
      CONFIG_NAMESPACE == !!configNamespace,
      CONFIG_KEY == !!configKey
    ) |>
    select(DOUBLE_VALUE, INTEGER_VALUE, LOGICAL_VALUE, CHARACTER_VALUE, RAW_VALUE) |>
    collect()

  # Chave inexistente devolve NULL
  if(nrow(configRow) == 0L){
    return(NULL)
  }

  ## Valor serializado volta ao objeto original

  # Conteudo da coluna binaria; NULL quando o valor e um vetor primitivo
  rawValue <- configRow$RAW_VALUE[[1L]]

  # Objeto com atributos ou estrutura, gravado serializado
  if(!is.null(rawValue)){
    return(unserialize(rawValue))
  }

  ## Vetor primitivo volta da unica coluna de lista preenchida
  configValue <- configRow |>
    select(DOUBLE_VALUE, INTEGER_VALUE, LOGICAL_VALUE, CHARACTER_VALUE) |>
    map(.f = 1L) |>
    compact() |>
    pluck(1L)

  # Retorna o vetor da chave
  return(configValue)
}
####
## Fim
#
