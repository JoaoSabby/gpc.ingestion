DuckdbOracleQueryTemplate <- function(fileTemplate, tagsTemplate = NULL){

  ## Monta a consulta Oracle a partir do template

  # Template sem tags e lido como esta
  querySQL <- TemplateRead(fileTemplate)

  # Template com tags tem os marcadores substituidos
  if(!is.null(tagsTemplate)){
    querySQL <- TemplateRender(
      fileTemplate = fileTemplate,
      tagsTemplate = tagsTemplate
    )
  }

  ## Executa a consulta no Oracle
  queryResult <- DuckdbOracleQuery(querySQL)

  # Retorna o resultado da consulta
  return(queryResult)
}
####
## Fim
#
