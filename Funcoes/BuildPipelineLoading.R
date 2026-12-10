BuildPipelineLoading <- function(){

  ## Monta os targets da fase Loading
  pipelineLoading <- tar_plan(

    ## Integrating: lote trocado pela particao de destino

    # Copia o stage final para a tabela _LOAD no Oracle
    loadTable = CopyLoadTableOracle(
      enrichedStage    = enrichedStage,
      tableConstraints = tableConstraints
    ),
    # Troca a particao de destino pela tabela _LOAD
    integratedTable = IntegrateLoadTableOracle(
      loadTable        = loadTable,
      ingestionContext = ingestionContext
    ),

    ## Reconciling: contagens conferidas no destino

    # Confere as linhas da particao com as linhas validas e devolve as contagens
    reconciledCounts = ReconcileTableOracle(
      integratedTable = integratedTable,
      enrichedStage   = enrichedStage
    )
  )

  ## Retorna a lista de targets da fase Loading para o BuildPipeline
  return(pipelineLoading)
}
####
## Fim
#
