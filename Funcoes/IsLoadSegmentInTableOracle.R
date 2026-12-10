IsLoadSegmentInTableOracle <- function(integratedTable){

  ## Procura, entre os segmentos da tabela final, o segmento em que o lote foi copiado
  nObjects <- as.numeric(DuckdbOracleQuery(TemplateRender(
    fileTemplate = "oracle_select_TABLE_DATA_OBJECT_ID.sql",
    tagsTemplate = list(
      tag_object_name = integratedTable$TABLE_NAME,
      tag_data_object_filter = sprintf(
        "= %s", format(integratedTable$LOAD_DATA_OBJECT_ID, scientific = FALSE)
      )
    )
  ))$N_OBJECTS)

  nObjects > 0
}
####
## Fim
#
