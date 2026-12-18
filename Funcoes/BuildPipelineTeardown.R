#' @title Montar os targets da fase Teardown
#'
#' @usage
#' BuildPipelineTeardown()
#'
#' @description
#' Monta, com `tar_plan()`, os nós da fase Teardown do pipeline de uma tabela em um mês.
#'
#' @details
#' Fecha a carga: grava a fase final do manifesto, apaga o que a carga criou e gera o
#' Ingestion Report. Nós: `concludedManifest`, `workTables` e `ingestionReport`.
#'
#' A função não tem lógica: cada nó é escrito como `nome = Funcao(argumento = target)`,
#' e os comentários `## <Etapa>: <descricao>` dão a etapa lida pela
#' \code{\link{ReadPipelineSteps}}.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(BuildPipelineTeardown, code = FALSE), "BuildPipelineTeardown")`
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
#' BuildPipelineTeardown()
#' }
#'
#' @export
BuildPipelineTeardown <- function(){

  ## Monta os targets da fase Teardown
  pipelineTeardown <- tar_plan(

    ## Closing: fase final do manifesto

    # Fecha o manifesto em CONCLUDED, ou em REGISTERED na particao ja carregada
    concludedManifest = PublishManifest(
      profileColumn = profileColumn,
      loadedPartition = loadedPartition
    ),

    ## Cleaning: TXT, schema de trabalho, _STAGE e chaves pipeline_

    # Apaga o TXT extraido, o schema de trabalho, a _STAGE e as chaves pipeline_
    workTables = DropWorkTables(
      concludedManifest = concludedManifest
    ),

    ## Reporting: Ingestion Report

    # Gera o Ingestion Report da tabela no mes
    ingestionReport = RenderIngestionReport(
      workTables = workTables
    )
  )

  # Retorna a lista de targets da fase Teardown para o BuildPipeline
  return(pipelineTeardown)
}
####
## Fim
#
