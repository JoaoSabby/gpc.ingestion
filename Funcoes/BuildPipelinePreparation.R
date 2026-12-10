BuildPipelinePreparation <- function(){

  ## Monta os targets da fase Preparation
  pipelinePreparation <- tar_plan(

    ## Cleansing: texto higienizado

    # Remove controles e espacos e devolve o stage higienizado
    cleanStage = CleanseStage(
      stageTable   = stageTable,
      sourceLayout = sourceLayout
    ),

    ## Validating: restricoes por linha e regras do lote

    # Le colunas, CHECKs, chaves e particionamento da tabela de destino
    tableConstraints = ReadTableConstraintsOracle(
      ingestionContext = ingestionContext
    ),
    # Aplica as restricoes por linha, grava a auditoria e devolve o stage tipado
    validStage = ValidateStageConstraints(
      cleanStage       = cleanStage,
      tableConstraints = tableConstraints,
      ingestionContext = ingestionContext
    ),
    # Aplica as regras do lote e devolve a contagem de linhas validas
    validBatch = ValidateStageBatch(
      validStage       = validStage,
      tableConstraints = tableConstraints,
      ingestionContext = ingestionContext
    ),

    ## Conforming: linhas validas no formato da tabela de destino

    # Separa as linhas validas, com as colunas na ordem do destino
    conformedStage = ConformStage(
      validStage       = validStage,
      validBatch       = validBatch,
      tableConstraints = tableConstraints
    ),

    ## Enriching: colunas derivadas proprias da tabela

    # Aplica o enriquecimento da tabela, quando existir, e devolve o stage final
    enrichedStage = EnrichStage(
      conformedStage   = conformedStage,
      tableConstraints = tableConstraints,
      ingestionContext = ingestionContext
    ),

    ## Profiling: estatisticas descritivas do lote

    # Calcula as estatisticas por coluna do stage final
    batchProfile = ProfileStage(
      enrichedStage    = enrichedStage,
      ingestionContext = ingestionContext
    )
  )

  ## Retorna a lista de targets da fase Preparation para o BuildPipeline
  return(pipelinePreparation)
}
####
## Fim
#
