ReadTableStructureOracle <- function(targetTable){

  ## Le do dicionario do Oracle a estrutura da tabela de destino

  # Colunas com tipo do motor de processamento, familia, escala e precisao de tempo
  oracleColumns <- DuckdbOracleQuery(
    TemplateRender(
      fileTemplate = "oracle_select_TABLE_COLUMNS.sql",
      tagsTemplate = list(
        tag_table_name = targetTable$TABLE_NAME
      )
    )
  )

  # CHECKs habilitados, sem os de nulidade simples
  oracleChecks <- DuckdbOracleQuery(
    TemplateRender(
      fileTemplate = "oracle_select_TABLE_CHECKS.sql",
      tagsTemplate = list(
        tag_table_name = targetTable$TABLE_NAME
      )
    )
  )

  # Colunas das chaves primaria e unicas, com a marca da chave unica da tabela
  oracleKeys <- DuckdbOracleQuery(
    TemplateRender(
      fileTemplate = "oracle_select_TABLE_KEYS.sql",
      tagsTemplate = list(
        tag_table_name = targetTable$TABLE_NAME
      )
    )
  )

  ## Reune a estrutura da tabela de destino
  tableStructure <- tibble(
    TABLE_NAME = targetTable$TABLE_NAME,
    COLUMNS = list(oracleColumns),
    CHECKS = list(oracleChecks),
    KEYS = list(oracleKeys),
    UNIQUE_KEY = list(oracleKeys$COLUMN_NAME[oracleKeys$IS_UNIQUE_KEY == 1L])
  )

  # Retorna a tabela, colunas, CHECKs, chaves e chave unica
  return(tableStructure)
}
####
## Fim
#
