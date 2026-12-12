IsLoadSegmentInTableOracle <- function(integratedTable){

  ## Procura, entre os segmentos da tabela final, o segmento em que o lote foi copiado
  nObjects <- DuckdbOracleQuery(
    TemplateRender(
      fileTemplate = "oracle_select_TABLE_DATA_OBJECT_ID.sql",
      tagsTemplate = list(
        tag_object_name = integratedTable$TABLE_NAME,
        tag_data_object_filter = paste("=", integratedTable$LOAD_DATA_OBJECT_ID)
      )
    )
  )$N_OBJECTS |>
    as.numeric()

  # Segmento do lote encontrado na tabela final
  isLoadSegmentInTable <- nObjects > 0

  # Retorna se o segmento do lote ja pertence a tabela final
  return(isLoadSegmentInTable)
}
####
## Fim
#
