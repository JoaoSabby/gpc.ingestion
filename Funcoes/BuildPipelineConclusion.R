BuildPipelineConclusion <- function(){

  ## Monta os targets da fase Conclusion
  pipelineConclusion <- tar_plan(

    ## Publishing: entrega registrada como concluida

    # Conclui o manifesto depois das estatisticas e do perfil
    concludedManifest = PublishManifest(
      tableStats = tableStats,
      profileColumn = profileColumn
    ),

    ## Cleaning: TXT, schema de trabalho e _STAGE removidos

    # Remove os TXT extraidos, o schema dk.INGESTION e a _STAGE no Oracle
    workTables = DropWorkTables(
      concludedManifest = concludedManifest
    )
  )

  # Retorna a lista de targets da fase Conclusion para o BuildPipeline
  return(pipelineConclusion)
}
####
## Fim
#
