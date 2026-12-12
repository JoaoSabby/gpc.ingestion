BuildPipelineFinish <- function(){

  ## Monta os targets da fase Finish
  pipelineFinish <- tar_plan(

    ## Sealing: particao fechada para escrita

    # Nomeia e fecha a particao, coleta estatisticas e descarta a _STAGE do Oracle
    sealedTable = SealTableOracle(
      reconciledCounts = reconciledCounts
    ),

    ## Publishing: registros de rastreabilidade da entrega

    # Grava o manifesto da entrega da tabela no mes
    ingestManifest = Publish_DI_INGEST_MANIFEST(
      sealedTable      = sealedTable,
      reconciledCounts = reconciledCounts
    ),
    # Grava as estatisticas das colunas do lote vinculadas ao manifesto
    profileColumn = Publish_DQ_PROFILE_COLUMN(
      batchProfile   = batchProfile,
      ingestManifest = ingestManifest
    ),

    ## Cleaning: tabelas de trabalho e arquivos extraidos removidos

    # Remove as tabelas de trabalho e os arquivos extraidos da tabela concluida
    droppedStage = DropStageTables(
      profileColumn = profileColumn
    )
  )

  # Retorna a lista de targets da fase Finish para o BuildPipeline
  return(pipelineFinish)
}
####
## Fim
#
