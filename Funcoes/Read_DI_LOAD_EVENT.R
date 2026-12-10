Read_DI_LOAD_EVENT <- function(tableCode, dataReferencia){

  ## Ultimo evento da tabela no mes e se ele ja tem manifesto
  DuckdbOracleQuery(TemplateRender(
    fileTemplate = "oracle_select_DI_LOAD_EVENT_LAST.sql",
    tagsTemplate = list(
      tag_table_code = tableCode,
      tag_data_reference_date = format(as.Date(dataReferencia))
    )
  ))
}
####
## Fim
#
