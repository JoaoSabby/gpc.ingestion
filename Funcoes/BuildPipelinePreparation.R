BuildPipelinePreparation <- function(){

  ## Monta os targets da fase Preparation
  pipelinePreparation <- tar_plan(

    ## Cleansing: texto higienizado

    # Remove controles e espacos e devolve a tabela higienizada
    cleanTable = CleanseTable(
      rawTable = rawTable
    ),

    ## Validating: estrutura e regras da tabela

    # Le colunas, CHECKs, chaves e chave unica da tabela de destino
    tableStructure = ReadTableStructureOracle(
      targetTable = targetTable
    ),
    # Cria a view com o texto de origem e o valor tipado de cada coluna
    typedTable = CastTable(
      cleanTable = cleanTable,
      sourceDataLayout = sourceDataLayout,
      tableStructure = tableStructure
    ),
    # Monta as regras de estrutura: campos, nulidade, tipo, tamanho, CHECKs e colunas extras
    structureRules = ComposeStructureRules(
      cleanTable = cleanTable,
      sourceDataLayout = sourceDataLayout,
      tableStructure = tableStructure
    ),
    # Aplica as regras de estrutura, grava a auditoria e conta as linhas rejeitadas
    auditTable = ValidateTableStructure(
      typedTable = typedTable,
      structureRules = structureRules
    ),
    # Aplica as regras da tabela e devolve as linhas validas
    tableRules = ValidateTableRules(
      rawTable = rawTable,
      auditTable = auditTable,
      tableStructure = tableStructure
    ),

    ## Conforming: linhas validas no formato da tabela de destino

    # Separa as linhas validas, com as colunas na ordem do destino
    conformedTable = ConformTable(
      tableRules = tableRules,
      tableStructure = tableStructure
    ),

    ## Enriching: colunas derivadas proprias da tabela

    # Aplica o enriquecimento da tabela, quando existir, e devolve a tabela final
    enrichedTable = EnrichTable(
      conformedTable = conformedTable
    ),

    ## Profiling: estatisticas descritivas da tabela

    # Calcula as estatisticas de cada coluna da tabela final
    columnProfile = ProfileTableColumns(
      enrichedTable = enrichedTable,
      tableStructure = tableStructure
    ),
    # Calcula a frequencia de valores das colunas de texto da tabela final
    valueProfile = ProfileTableValues(
      enrichedTable = enrichedTable,
      tableStructure = tableStructure
    )
  )

  # Retorna a lista de targets da fase Preparation para o BuildPipeline
  return(pipelinePreparation)
}
####
## Fim
#
