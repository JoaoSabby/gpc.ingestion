BuildPipelineIntegration <- function(){

  ## Monta os targets da fase Integration
  pipelineIntegration <- tar_plan(

    ## Staging: linhas sem apontamento copiadas e validadas na _STAGE do Oracle

    # Recria a _STAGE com as constraints desabilitadas e copia as linhas sem apontamento
    stageTable = CopyTableStageOracle(
      enrichedTable = enrichedTable,
      tableStructure = tableStructure
    ),
    # Habilita as constraints com EXCEPTIONS INTO e aponta as linhas que as violam
    stageExceptions = ValidateTableStageOracle(
      stageTable = stageTable
    ),

    ## Publishing: pendencias de auditoria e perfil das linhas validas

    # Grava as linhas com apontamento na DI_INGEST_AUDIT e conta lidas, validas e rejeitadas
    auditTable = PublishAudit(
      stageExceptions = stageExceptions
    ),
    # Monta e grava o perfil das colunas com as linhas sem apontamento
    profileColumn = PublishProfile(
      stageExceptions = stageExceptions,
      tableStructure = tableStructure
    ),

    ## Inserting: linhas validas na tabela oficial

    # Registra a validacao, aplica o limite de rejeicao e insere (APPEND) ou mescla (MERGE)
    insertedTable = InsertTableOracle(
      auditTable = auditTable,
      tableStructure = tableStructure
    ),

    ## Reconciling: contagens conferidas no destino

    # Confere as linhas carregadas com as validas e com a particao do mes
    reconciledTable = ReconcileTableOracle(
      insertedTable = insertedTable
    ),

    ## Sealing: particao fechada para escrita

    # Nomeia a particao e a fecha para escrita
    sealedTable = SealTableOracle(
      reconciledTable = reconciledTable
    ),
    # Coleta as estatisticas do otimizador da particao selada
    tableStats = GatherTableStatsOracle(
      sealedTable = sealedTable
    )
  )

  # Retorna a lista de targets da fase Integration para o BuildPipeline
  return(pipelineIntegration)
}
####
## Fim
#
