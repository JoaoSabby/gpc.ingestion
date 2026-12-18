#' @title Montar os targets da fase Staging
#'
#' @usage
#' BuildPipelineStaging()
#'
#' @description
#' Monta, com `tar_plan()`, os nós da fase Staging do pipeline de uma tabela em um mês.
#'
#' @details
#' Carrega o TXT no DuckDB e converte as colunas nos tipos da carga. Nós: `sourceData` e
#' `dataType`.
#'
#' A função não tem lógica: cada nó é escrito como `nome = Funcao(argumento = target)`,
#' e os comentários `## <Etapa>: <descricao>` dão a etapa lida pela
#' \code{\link{ReadPipelineSteps}}.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(BuildPipelineStaging, code = FALSE), "BuildPipelineStaging")`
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
#' BuildPipelineStaging()
#' }
#'
#' @export
BuildPipelineStaging <- function(){

  ## Monta os targets da fase Staging
  pipelineStaging <- tar_plan(

    ## Loading: linhas do TXT

    # Le o TXT linha a linha, com o numero da linha fisica e os campos
    sourceData = LoadSourceData(
      sourceDataFile = sourceDataFile,
      columnMapping = columnMapping
    ),

    ## Typing: tabela tipada

    # Converte as colunas nos tipos da carga e trata o texto das colunas VARCHAR2 e CHAR
    dataType = CastDataType(
      sourceData = sourceData,
      columnMapping = columnMapping
    )
  )

  # Retorna a lista de targets da fase Staging para o BuildPipeline
  return(pipelineStaging)
}
####
## Fim
#
