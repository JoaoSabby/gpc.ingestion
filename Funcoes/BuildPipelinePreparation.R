BuildPipelinePreparation <- function(){

  ## Monta os targets da fase Preparation
  pipelinePreparation <- tar_plan(

    ## Cleansing: texto higienizado

    # Remove controles e espacos e devolve a tabela higienizada
    cleanTable = CleanseTable(
      rawTable = rawTable
    ),

    ## Validating: restricoes por linha e regras da tabela

    # Le colunas, CHECKs, chaves e chave unica da tabela de destino
    tableStructure = ReadTableStructureOracle(
      targetTable = targetTable
    ),
    # Aplica as restricoes por linha, grava a auditoria e devolve a tabela tipada
    typedTable = ValidateTableStructure(
      cleanTable = cleanTable,
      sourceDataLayout = sourceDataLayout,
      tableStructure = tableStructure
    ),
    # Aplica as regras da tabela e devolve a contagem de linhas validas
    tableRules = ValidateTableRules(
      typedTable = typedTable,
      tableStructure = tableStructure
    ),

    ## Conforming: linhas validas no formato da tabela de destino

    # Separa as linhas validas, com as colunas na ordem do destino
    conformedTable = ConformTable(
      typedTable = typedTable,
      tableRules = tableRules,
      tableStructure = tableStructure
    ),

    ## Enriching: colunas derivadas proprias da tabela

    # Aplica o enriquecimento da tabela, quando existir, e devolve a tabela final
    enrichedTable = EnrichTable(
      conformedTable = conformedTable,
      tableStructure = tableStructure
    ),

    ## Profiling: estatisticas descritivas da tabela

    # Calcula as estatisticas por coluna da tabela final
    tableProfile = ProfileTable(
      enrichedTable = enrichedTable
    )
  )

  # Retorna a lista de targets da fase Preparation para o BuildPipeline
  return(pipelinePreparation)
}
####
## Fim
#
