BuildPipelineFinish <- function(){

  ## Monta os targets da fase Finish
  pipelineFinish <- tar_plan(

    ## Sealing: particao fechada para escrita

    # Nomeia e fecha a particao, coleta estatisticas e descarta a _LOAD
    sealedTable = SealTableOracle(
      reconciledCounts = reconciledCounts,
      ingestionContext = ingestionContext
    ),

    ## Publishing: registros de rastreabilidade do evento

    # Grava o manifesto do evento concluido
    loadManifest = Publish_DI_LOAD_MANIFEST(
      sealedTable      = sealedTable,
      reconciledCounts = reconciledCounts,
      ingestionContext = ingestionContext
    ),
    # Grava as estatisticas do lote vinculadas ao manifesto
    loadProfile = Publish_DI_LOAD_PROFILE(
      batchProfile = batchProfile,
      loadManifest = loadManifest
    )
  )

  ## Retorna a lista de targets da fase Finish para o BuildPipeline
  return(pipelineFinish)
}
####
## Fim
#
