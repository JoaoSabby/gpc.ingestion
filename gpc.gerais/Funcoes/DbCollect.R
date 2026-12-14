DbCollect <- function(lazyTable, logger = TRUE){

  ## Le o resultado da consulta no banco
  queryResult <- collect(lazyTable)

  ## Registra a consulta no log do pipeline
  if(logger){
    LoggerPipelineQuery(
      SQL = as.character(sql_render(lazyTable)),
      ROWS = as.integer64(nrow(queryResult))
    )
  }

  # Retorna o resultado da consulta
  return(queryResult)
}
####
## Fim
#
