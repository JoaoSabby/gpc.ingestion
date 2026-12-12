BuildPipelineBegin <- function(){

  ## Monta os targets da fase Begin
  pipelineBegin <- tar_plan(

    ## Contexting: evento da tabela e do mes registrado no Oracle

    # Registra o evento gravado pela task e devolve o contexto do pipeline; roda em toda
    # execucao para pegar o evento novo ou retomado
    tar_target(
      name    = ingestionContext,
      command = Publish_DI_LOAD_EVENT(),
      cue     = tar_cue(mode = "always")
    )
  )

  # Retorna a lista de targets da fase Begin para o BuildPipeline
  return(pipelineBegin)
}
####
## Fim
#
