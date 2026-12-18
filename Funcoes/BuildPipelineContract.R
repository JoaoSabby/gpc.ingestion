#' @title Montar os targets da fase Contract
#'
#' @usage
#' BuildPipelineContract()
#'
#' @description
#' Monta, com `tar_plan()`, os nós da fase Contract do pipeline de uma tabela em um mês.
#'
#' @details
#' Monta o contrato da carga: lê o dicionário da tabela de destino e compõe o mapeamento
#' das colunas e a chave única. Nós: `tableStructure`, `columnMapping` e `uniqueKey`.
#'
#' A função não tem lógica: cada nó é escrito como `nome = Funcao(argumento = target)`,
#' e os comentários `## <Etapa>: <descricao>` dão a etapa lida pela
#' \code{\link{ReadPipelineSteps}}.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(BuildPipelineContract, code = FALSE), "BuildPipelineContract")`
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
#' BuildPipelineContract()
#' }
#'
#' @export
BuildPipelineContract <- function(){

  ## Monta os targets da fase Contract
  pipelineContract <- tar_plan(

    ## Reading: dicionario da tabela de destino

    # Le colunas, CHECKs e annotations da tabela de destino
    tableStructure = ReadTableStructureOracle(
      targetTable = targetTable
    ),

    ## Mapping: mapeamento das colunas e chave unica

    # Liga cada campo do layout a sua coluna no Oracle e aborta com coluna a mais no TXT
    columnMapping = ComposeColumnMapping(
      sourceLayout = sourceLayout,
      tableStructure = tableStructure
    ),
    # Le as colunas da chave unica da tabela de destino
    uniqueKey = ComposeUniqueKey(
      tableStructure = tableStructure
    )
  )

  # Retorna a lista de targets da fase Contract para o BuildPipeline
  return(pipelineContract)
}
####
## Fim
#
