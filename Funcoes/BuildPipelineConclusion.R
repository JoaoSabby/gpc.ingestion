#' @title Montar os targets da fase Conclusion
#'
#' @usage
#' BuildPipelineConclusion()
#'
#' @description
#' Monta, com `tar_plan()`, os nós da fase Conclusion do pipeline de uma tabela em um
#' mês.
#'
#' @details
#' Registra a entrega como concluída no manifesto (`concludedManifest`) e apaga o TXT
#' extraído, o schema de trabalho e a `_STAGE` (`workTables`). Por último, gera o Painel
#' Ingestion da entrega (`ingestionPanel`).
#'
#' A função não tem lógica: cada nó é escrito como `nome = Funcao(argumento = target)`,
#' e os comentários `## <Etapa>:` do plano dão a etapa gravada no log do pipeline por
#' \code{\link{LoggerPipelineStart}}.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(BuildPipelineConclusion, code = FALSE), "BuildPipelineConclusion")`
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
#' BuildPipelineConclusion()
#' }
#'
#' @export
BuildPipelineConclusion <- function(){

  ## Monta os targets da fase Conclusion
  pipelineConclusion <- tar_plan(

    ## Publishing: entrega registrada como concluida

    # Conclui o manifesto depois das estatisticas e do perfil
    concludedManifest = PublishManifest(
      tableStats = tableStats,
      profileColumn = profileColumn
    ),

    ## Cleaning: TXT, schema de trabalho e _STAGE removidos

    # Remove os TXT extraidos, o schema dk.INGESTION e a _STAGE no Oracle
    workTables = DropWorkTables(
      concludedManifest = concludedManifest
    ),

    ## Reporting: Painel Ingestion da entrega gerado

    # Gera o Painel Ingestion com o manifesto e a auditoria da entrega, depois da limpeza
    ingestionPanel = CreateIngestionPanel(
      workTables = workTables
    )
  )

  # Retorna a lista de targets da fase Conclusion para o BuildPipeline
  return(pipelineConclusion)
}
####
## Fim
#
