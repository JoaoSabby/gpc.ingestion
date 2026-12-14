DuckdbOracleQueryTemplate <- function(fileTemplate, tagsTemplate = NULL, logger = TRUE){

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
  queryResult <- DuckdbOracleQuery(
    querySQL = querySQL,
    logger = FALSE
  )

  ## Registra a consulta no log do pipeline
  if(logger){
    LoggerPipelineQuery(
      TEMPLATE = fileTemplate,
      SQL = querySQL,
      ROWS = as.integer64(nrow(queryResult))
    )
  }

  # Retorna o resultado da consulta
  return(queryResult)
}
####
## Fim
#
