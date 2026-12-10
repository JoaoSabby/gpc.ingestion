SealTableOracle <- function(reconciledCounts, ingestionContext){

  ## Tags comuns da tabela e da particao
  tableTags <- list(tag_table_name = reconciledCounts$TABLE_NAME)

  ## Nomeia a particao e a fecha para escrita
  DuckdbOracleExecute(TemplateRender(
    fileTemplate = "oracle_alter_PARTITION_READ_ONLY.sql",
    tagsTemplate = c(tableTags, list(
      tag_partition_name = reconciledCounts$PARTITION_NAME,
      tag_partition_alter = reconciledCounts$PARTITION_ALTER
    ))
  ))

  ## Estatisticas da particao carregada
  DuckdbOracleExecute(TemplateRender(
    fileTemplate = "oracle_gather_TABLE_STATS.sql",
    tagsTemplate = c(tableTags, list(
      tag_partition_literal = sprintf("'%s'", reconciledCounts$PARTITION_NAME)
    ))
  ))

  ## Descarta a _LOAD, que guarda a versao anterior da particao
  DuckdbOracleExecute(TemplateRender(
    fileTemplate = "oracle_drop_TABLE_LOAD.sql", tagsTemplate = tableTags
  ))

  list(TABLE_NAME = reconciledCounts$TABLE_NAME, PARTITION_NAME = reconciledCounts$PARTITION_NAME)
}
####
## Fim
#
