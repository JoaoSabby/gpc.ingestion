SealTableOracle <- function(reconciledCounts, ingestionContext){

  ## Reune a tabela e a particao carregada

  # Tag comum aos comandos da tabela
  tableTags <- list(tag_table_name = reconciledCounts$TABLE_NAME)

  # Nome final da particao carregada
  partitionName <- reconciledCounts$PARTITION_NAME

  ## Nomeia a particao e a fecha para escrita
  DuckdbOracleExecute(
    TemplateRender(
      fileTemplate = "oracle_alter_PARTITION_READ_ONLY.sql",
      tagsTemplate = c(
        tableTags,
        list(
          tag_partition_name = partitionName,
          tag_partition_alter = reconciledCounts$PARTITION_ALTER
        )
      )
    )
  )

  ## Coleta as estatisticas da particao carregada
  DuckdbOracleExecute(
    TemplateRender(
      fileTemplate = "oracle_gather_TABLE_STATS.sql",
      tagsTemplate = c(tableTags, list(tag_partition_literal = paste0("'", partitionName, "'")))
    )
  )

  ## Descarta a _LOAD, que guarda a versao anterior da particao
  DuckdbOracleExecute(
    TemplateRender(
      fileTemplate = "oracle_drop_TABLE_LOAD.sql",
      tagsTemplate = tableTags
    )
  )

  ## Descreve a particao selada
  sealedTable <- list(
    TABLE_NAME = reconciledCounts$TABLE_NAME,
    PARTITION_NAME = partitionName
  )

  # Retorna a tabela e a particao seladas
  return(sealedTable)
}
####
## Fim
#
