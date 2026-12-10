BuildPipelineBegin <- function(){

  ## Monta os targets da fase Begin
  pipelineBegin <- tar_plan(

    ## Contexting: contexto do evento gravado pela RunPipeline

    # Le o contexto do evento e devolve tabela, mes, modo de carga e ZIP de origem
    ingestionContext = ReadIngestionContext(
      contextFile = contextFile
    )
  )

  ## Retorna a lista de targets da fase Begin para o BuildPipeline
  return(pipelineBegin)
}
####
## Fim
#
