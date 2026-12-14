SealTableOracle <- function(reconciledTable){

  ## Nomeia a particao e a fecha para escrita
  LoggerPipelineBlock("Nomeia a particao e a fecha para escrita")
  DuckdbOracleExecuteTemplate(
    fileTemplate = "oracle_alter_PARTITION_READ_ONLY.sql",
    tagsTemplate = list(
      tag_table_name = reconciledTable$TABLE_NAME,
      tag_partition_name = reconciledTable$PARTITION_NAME,
      tag_partition_alter = reconciledTable$PARTITION_ALTER
    )
  )

  ## Monta a particao selada: chave da carga, tabela e nome final da particao
  LoggerPipelineBlock("Monta a particao selada: chave da carga, tabela e nome final da particao")
  sealedTable <- select(reconciledTable, TABLE_CODE, DATA_REFERENCIA, TABLE_NAME, PARTITION_NAME)

  # Retorna a particao selada
  return(sealedTable)
}
####
## Fim
#
