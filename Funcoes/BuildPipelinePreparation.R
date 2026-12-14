BuildPipelinePreparation <- function(){

  ## Monta os targets da fase Preparation
  pipelinePreparation <- tar_plan(

    ## Validating: regras do arquivo importado

    # Reprova coluna nova, aplica a regra do MERGE e aponta as linhas com chave repetida
    validatedTable = ValidateTableBatch(
      sourceTable = sourceTable,
      tableStructure = tableStructure
    ),

    ## Enriching: colunas derivadas proprias da tabela

    # Aplica o enriquecimento da tabela, quando existir
    enrichedTable = EnrichTable(
      validatedTable = validatedTable
    )
  )

  # Retorna a lista de targets da fase Preparation para o BuildPipeline
  return(pipelinePreparation)
}
####
## Fim
#
