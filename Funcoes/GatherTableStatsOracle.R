GatherTableStatsOracle <- function(sealedTable){

  ## Coleta as estatisticas do otimizador da particao selada
  LoggerPipelineBlock("Coleta as estatisticas do otimizador da particao selada")
  DuckdbOracleExecuteTemplate(
    fileTemplate = "oracle_gather_TABLE_STATS.sql",
    tagsTemplate = list(
      tag_table_name = sealedTable$TABLE_NAME,
      tag_partition_name = sealedTable$PARTITION_NAME
    )
  )

  # Retorna a particao com estatisticas coletadas
  return(sealedTable)
}
####
## Fim
#
