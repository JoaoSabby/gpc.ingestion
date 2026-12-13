BuildPipelineVerification <- function(){

  ## Monta os targets da fase Verification
  pipelineVerification <- tar_plan(

    ## Checking: dependencias da carga conferidas antes de qualquer processamento

    # Confere o ZIP e seus arquivos de dados e de layout e devolve o lote da carga
    sourceBatch = CheckSourceZip(),
    # Confere que o ZIP nao foi entregue em outro mes da tabela e devolve seu hash
    sourceZipHash = CheckSourceZipHash(
      sourceBatch = sourceBatch
    ),
    # Confere a existencia e o particionamento da tabela de destino conforme o modo de carga
    targetTable = CheckTableOracle(
      sourceBatch = sourceBatch
    )
  )

  # Retorna a lista de targets da fase Verification para o BuildPipeline
  return(pipelineVerification)
}
####
## Fim
#
