DropStageTableOracle <- function(profileColumn){

  ## Remove a _STAGE da tabela no Oracle
  DuckdbOracleExecute(
    TemplateRender(
      fileTemplate = "oracle_drop_TABLE_STAGE.sql",
      tagsTemplate = list(
        tag_table_name = profileColumn$TABLE_NAME
      )
    )
  )

  # Retorna a tabela concluida
  return(profileColumn)
}
####
## Fim
#
