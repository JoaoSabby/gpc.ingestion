#' @title Montar os targets da fase Preparation
#'
#' @usage
#' BuildPipelinePreparation()
#'
#' @description
#' Monta, com `tar_plan()`, os nós da fase Preparation do pipeline de uma tabela em um
#' mês.
#'
#' @details
#' Valida o lote importado, com chave repetida e regras do MERGE (`validatedTable`), e
#' enriquece a tabela de trabalho (`enrichedTable`).
#'
#' A função não tem lógica: cada nó é escrito como `nome = Funcao(argumento = target)`,
#' e os comentários `## <Etapa>:` do plano dão a etapa gravada no log do pipeline por
#' \code{\link{LoggerPipelineStart}}.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(BuildPipelinePreparation, code = FALSE), "BuildPipelinePreparation")`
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
#' BuildPipelinePreparation()
#' }
#'
#' @export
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
