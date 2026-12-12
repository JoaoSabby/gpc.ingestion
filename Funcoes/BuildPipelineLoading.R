BuildPipelineLoading <- function(){

  ## Monta os targets da fase Loading
  pipelineLoading <- tar_plan(

    ## Integrating: lote inserido na tabela oficial

    # Copia o stage final para a tabela _STAGE no Oracle
    stageTableOracle = CopyStageTableOracle(
      enrichedStage    = enrichedStage,
      tableConstraints = tableConstraints
    ),
    # Substitui as linhas da particao de destino pelas da _STAGE
    loadedTable = LoadTableOracle(
      stageTableOracle = stageTableOracle
    ),

    ## Reconciling: contagens conferidas no destino

    # Confere as linhas da particao com as linhas validas e devolve as contagens
    reconciledCounts = ReconcileTableOracle(
      loadedTable   = loadedTable,
      enrichedStage = enrichedStage
    )
  )

  # Retorna a lista de targets da fase Loading para o BuildPipeline
  return(pipelineLoading)
}
####
## Fim
#
