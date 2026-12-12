BuildPipelineBegin <- function(){

  ## Monta os targets da fase Begin
  pipelineBegin <- tar_plan(

    ## Hashing: integridade do ZIP de origem

    # Confere o ZIP da tabela e devolve seu caminho e o hash SHA-256
    sourceZip = HashSourceZip()
  )

  # Retorna a lista de targets da fase Begin para o BuildPipeline
  return(pipelineBegin)
}
####
## Fim
#
