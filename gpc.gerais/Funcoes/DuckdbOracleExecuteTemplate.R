DuckdbOracleExecuteTemplate <- function(fileTemplate, tagsTemplate = NULL, logger = TRUE){

  ## Monta o comando Oracle a partir do template

  # Template sem tags e lido como esta
  querySQL <- TemplateRead(fileTemplate)

  # Template com tags tem os marcadores substituidos
  if(!is.null(tagsTemplate)){
    querySQL <- TemplateRender(
      fileTemplate = fileTemplate,
      tagsTemplate = tagsTemplate
    )
  }

  ## Executa o comando no Oracle
  affectedRows <- DuckdbOracleExecute(
    querySQL = querySQL,
    logger = FALSE
  )

  ## Registra o comando no log do pipeline
  if(logger){
    LoggerPipelineQuery(
      TEMPLATE = fileTemplate,
      SQL = querySQL,
      ROWS = affectedRows
    )
  }

  # Retorna o numero de linhas afetadas
  return(invisible(affectedRows))
}
####
## Fim
#
