#' @title Montar os targets da fase Publication
#'
#' @usage
#' BuildPipelinePublication()
#'
#' @description
#' Monta, com `tar_plan()`, os nós da fase Publication do pipeline de uma tabela em um mês.
#'
#' @details
#' Publica a carga no Oracle: valida na _STAGE, grava a auditoria, insere na oficial,
#' reconcilia, sela, coleta estatísticas e grava o perfil. Nós: `stageTable`,
#' `stageExceptions`, `auditTable`, `insertedTable`, `reconciledTable`, `sealedTable`,
#' `tableStats` e `profileColumn`.
#'
#' A função não tem lógica: cada nó é escrito como `nome = Funcao(argumento = target)`,
#' e os comentários `## <Etapa>: <descricao>` dão a etapa lida pela
#' \code{\link{ReadPipelineSteps}}.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(BuildPipelinePublication, code = FALSE), "BuildPipelinePublication")`
#'
#' @return Lista de objetos de target da fase, consumida por \code{\link{BuildPipeline}}.
#'
#' @seealso \code{\link{BuildPipeline}}, \code{\link[tarchetypes]{tar_plan}}
#'
#' @references
#' The targets R Package User Manual. \url{https://books.ropensci.org/targets/}
#'
#' tarchetypes: Archetypes for Targets. \url{https://docs.ropensci.org/tarchetypes/}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' BuildPipelinePublication()
#' }
#'
#' @export
BuildPipelinePublication <- function(){

  ## Monta os targets da fase Publication
  pipelinePublication <- tar_plan(

    ## Copying: linhas sem apontamento validadas na _STAGE do Oracle

    # Recria a _STAGE com as constraints desabilitadas e copia as linhas sem apontamento
    stageTable = CopyTableStageOracle(
      dataBatch = dataBatch,
      tableStructure = tableStructure
    ),
    # Habilita as constraints com EXCEPTIONS INTO e aponta as linhas que as violam
    stageExceptions = ValidateTableStageOracle(
      stageTable = stageTable
    ),

    ## Auditing: pendencias de auditoria

    # Grava as linhas com apontamento na DI_INGEST_AUDIT e conta lidas, validas e rejeitadas
    auditTable = PublishAudit(
      stageExceptions = stageExceptions
    ),

    ## Inserting: linhas validas na tabela oficial

    # Registra a validacao, aplica o limite de rejeicao e insere (APPEND) ou mescla (MERGE)
    insertedTable = InsertTableOracle(
      auditTable = auditTable,
      tableStructure = tableStructure,
      uniqueKey = uniqueKey
    ),

    ## Reconciling: contagens conferidas no destino

    # Confere as linhas carregadas com as validas e com a particao do mes
    reconciledTable = ReconcileTableOracle(
      insertedTable = insertedTable
    ),

    ## Sealing: particao fechada para escrita

    # Nomeia a particao e a fecha para escrita
    sealedTable = SealTableOracle(
      reconciledTable = reconciledTable,
      targetTable = targetTable
    ),

    ## Profiling: estatisticas e perfil

    # Coleta as estatisticas do otimizador, com histograma de frequencia nas ENUM e BINARY
    tableStats = GatherTableStatsOracle(
      sealedTable = sealedTable,
      tableStructure = tableStructure
    ),
    # Grava o perfil da tabela e das colunas na DQ_PROFILE_TABLE e na DQ_PROFILE_COLUMN
    profileColumn = PublishProfile(
      tableStats = tableStats,
      tableStructure = tableStructure
    )
  )

  # Retorna a lista de targets da fase Publication para o BuildPipeline
  return(pipelinePublication)
}
####
## Fim
#
