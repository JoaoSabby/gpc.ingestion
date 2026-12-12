Read_DI_LOAD_EVENT <- function(tableCode, dataReferencia){

  ## Le o ultimo evento da tabela no mes e se ele ja tem manifesto e perfil
  lastLoadEvent <- DuckdbOracleQuery(
    TemplateRender(
      fileTemplate = "oracle_select_DI_LOAD_EVENT_LAST.sql",
      tagsTemplate = list(
        tag_table_code = tableCode,
        tag_data_reference_date = as.character(as.Date(dataReferencia))
      )
    )
  )

  # Retorna o ultimo evento; vazio quando a tabela nao tem evento no mes
  return(lastLoadEvent)
}
####
## Fim
#
