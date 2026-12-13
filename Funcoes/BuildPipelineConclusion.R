BuildPipelineConclusion <- function(){

  ## Monta os targets da fase Conclusion
  pipelineConclusion <- tar_plan(

    ## Publishing: registros de rastreabilidade da entrega

    # Grava o manifesto da entrega da tabela no mes
    ingestManifest = Publish_DI_INGEST_MANIFEST(
      sourceZip = sourceZip,
      sourceZipHash = sourceZipHash,
      sourceDataFile = sourceDataFile,
      rawTable = rawTable,
      reconciledTable = reconciledTable,
      tableStats = tableStats
    ),
    # Grava o perfil das colunas da tabela vinculado ao manifesto
    profileColumn = Publish_DQ_PROFILE_COLUMN(
      columnProfile = columnProfile,
      valueProfile = valueProfile,
      ingestManifest = ingestManifest
    ),

    ## Cleaning: tabelas de trabalho removidas

    # Remove as tabelas de trabalho da tabela no motor de processamento
    workTables = DropWorkTables(
      profileColumn = profileColumn
    ),
    # Remove a _STAGE da tabela no Oracle
    stageTable = DropStageTableOracle(
      profileColumn = profileColumn
    )
  )

  # Retorna a lista de targets da fase Conclusion para o BuildPipeline
  return(pipelineConclusion)
}
####
## Fim
#
