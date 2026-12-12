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
    # Grava as estatisticas do lote vinculadas ao manifesto, no lugar das do mesmo mes
    loadProfile = Publish_DI_LOAD_PROFILE(
      batchProfile     = batchProfile,
      loadManifest     = loadManifest,
      ingestionContext = ingestionContext
    ),

    ## Cleaning: tabelas de trabalho e arquivos extraidos removidos

    # Remove as tabelas de trabalho e os arquivos extraidos do evento concluido
    droppedStage = DropStageTables(
      loadProfile      = loadProfile,
      ingestionContext = ingestionContext
    )
  )

  # Retorna a lista de targets da fase Finish para o BuildPipeline
  return(pipelineFinish)
}
####
## Fim
#
