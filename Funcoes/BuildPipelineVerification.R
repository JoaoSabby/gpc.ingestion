BuildPipelineVerification <- function(){

  ## Monta os targets da fase Verification
  pipelineVerification <- tar_plan(

    ## Checking: dependencias da carga conferidas antes de qualquer processamento

    # Confere o ZIP e seus arquivos de dados e de layout e devolve a descricao do ZIP da carga
    sourceZip = CheckSourceZip(),
    # Confere que o ZIP nao foi entregue em outro mes da tabela e devolve seu hash
    sourceZipHash = CheckSourceZipHash(
      sourceZip = sourceZip
    ),
    # Confere a existencia e o particionamento da tabela de destino conforme o modo de carga
    targetTable = CheckTableOracle(
      sourceZip = sourceZip
    )
  )

  # Retorna a lista de targets da fase Verification para o BuildPipeline
  return(pipelineVerification)
}
####
## Fim
#
