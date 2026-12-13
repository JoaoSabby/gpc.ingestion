BuildPipelineIntegration <- function(){

  ## Monta os targets da fase Integration
  pipelineIntegration <- tar_plan(

    ## Integrating: tabela final inserida na tabela oficial

    # Copia a tabela final para a tabela _STAGE no Oracle
    stageTableOracle = CopyStageTableOracle(
      enrichedTable = enrichedTable,
      tableStructure = tableStructure
    ),
    # Substitui as linhas da particao de destino pelas da _STAGE
    loadedTable = LoadTableOracle(
      stageTableOracle = stageTableOracle,
      tableStructure = tableStructure
    ),

    ## Reconciling: contagens conferidas no destino

    # Confere as linhas da particao com as da _STAGE e devolve as linhas carregadas
    reconciledTable = ReconcileTableOracle(
      stageTableOracle = stageTableOracle,
      loadedTable = loadedTable
    ),

    ## Sealing: particao fechada para escrita

    # Nomeia a particao e a fecha para escrita
    sealedTable = SealTableOracle(
      reconciledTable = reconciledTable
    ),
    # Coleta as estatisticas do otimizador da particao selada
    tableStats = GatherTableStatsOracle(
      sealedTable = sealedTable
    )
  )

  # Retorna a lista de targets da fase Integration para o BuildPipeline
  return(pipelineIntegration)
}
####
## Fim
#
