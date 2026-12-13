BuildPipelineConclusion <- function(){

  ## Monta os targets da fase Conclusion
  pipelineConclusion <- tar_plan(

    ## Publishing: registros de rastreabilidade da entrega

    # Grava o manifesto da entrega da tabela no mes
    ingestManifest = Publish_DI_INGEST_MANIFEST(
      sourceBatch      = sourceBatch,
      sourceZipHash    = sourceZipHash,
      sourceDataFile   = sourceDataFile,
      reconciledCounts = reconciledCounts,
      sealedTable      = sealedTable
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

  # Retorna a lista de targets da fase Conclusion para o BuildPipeline
  return(pipelineConclusion)
}
####
## Fim
#
