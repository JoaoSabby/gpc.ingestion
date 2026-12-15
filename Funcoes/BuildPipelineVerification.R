#' @title Montar os targets da fase Verification
#'
#' @usage
#' BuildPipelineVerification()
#'
#' @description
#' Monta, com `tar_plan()`, os nós da fase Verification do pipeline de uma tabela em um
#' mês.
#'
#' @details
#' Grava no store o plano lido pelo monitor do pipeline (`pipelinePlan`) e confere as
#' dependências da carga antes de qualquer processamento: o ZIP e os
#' arquivos de dados e de layout dentro dele (`sourceZip`), o ZIP repetido em outro mês
#' pelo SHA-256 (`sourceZipHash`) e a tabela de destino no Oracle (`targetTable`).
#'
#' A função não tem lógica: cada nó é escrito como `nome = Funcao(argumento = target)`,
#' e os comentários `## <Etapa>:` do plano dão a etapa gravada no log do pipeline por
#' \code{\link{LoggerPipelineStart}}.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(BuildPipelineVerification, code = FALSE), "BuildPipelineVerification")`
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
#' BuildPipelineVerification()
#' }
#'
#' @export
BuildPipelineVerification <- function(){

  ## Monta os targets da fase Verification
  pipelineVerification <- tar_plan(

    ## Planning: plano lido pelo monitor do pipeline, gravado antes dos demais passos

    # Grava no store o plano do monitor: carga, servicos, fontes e passos com dependencias
    pipelinePlan = PublishMonitorPlan(),

    ## Checking: dependencias da carga conferidas antes de qualquer processamento

    # Confere o ZIP e seus arquivos de dados e de layout e devolve a descricao do ZIP da carga
    sourceZip = CheckSourceZip(),
    # Confere que o ZIP nao foi entregue em outro mes da tabela e devolve seu hash
    sourceZipHash = CheckSourceZipHash(
      sourceZip = sourceZip
    ),
    # Confere a existencia da tabela de destino no Oracle
    targetTable = CheckTableOracle(
      sourceZip = sourceZip
    )
  )

  # Retorna a lista de targets da fase Verification para o BuildPipeline
  return(pipelineVerification)
}
####
## Fim
#
