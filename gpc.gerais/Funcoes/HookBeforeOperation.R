#' @title Preparar o processo do worker antes de cada nó
#'
#' @usage
#' HookBeforeOperation()
#'
#' @description
#' Prepara o processo que executa o nó do pipeline: resolve os conflitos de nomes entre
#' pacotes, limpa o catálogo do cliente quack e configura o logger do pipeline.
#'
#' @details
#' É aplicada a todos os nós por \code{tar_hook_before()} na
#' \code{\link{BuildPipeline}}, depois do \code{tar_hook_outer()}. Os conflitos são
#' resolvidos pelo script \code{ResolveFunctionNameConflict.R} do \code{gpc.gerais}; o
#' catálogo, por \code{\link{DuckdbClearCache}}, pois o nó anterior pode ter rodado em
#' outro worker; e o logger, por \code{\link{LoggerPipelineStart}}. Os blocos do hook
#' são registrados depois do logger configurado.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(HookBeforeOperation, code = FALSE), "HookBeforeOperation")`
#'
#' @return \code{invisible(TRUE)} ao concluir a preparação.
#'
#' @seealso \code{\link{HookOuterOperation}}, \code{\link{LoggerPipelineStart}},
#'   \code{\link{BuildPipeline}}
#'
#' @references
#' targets: tar_hook_before.
#' \url{https://docs.ropensci.org/targets/reference/tar_hook_before.html}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' HookBeforeOperation()
#' }
#'
#' @export
HookBeforeOperation <- function(){

  ## Resolve os nomes repetidos entre os pacotes no processo do worker
  source("/soft/bdq/link/ufrgs/gpc.gerais/Sources/ResolveFunctionNameConflict.R")

  ## Limpa o catalogo guardado pelo cliente quack, pois o no anterior pode ter rodado em outro
  ## worker e criado tabelas que este processo ainda nao enxerga
  DuckdbClearCache()

  ## Configura o logger do processo que executa a operacao
  LoggerPipelineStart()

  ## Registra os blocos deste hook, depois do logger configurado para o no

  # Conflitos resolvidos
  LoggerPipelineBlock("Resolve os nomes repetidos entre os pacotes no processo do worker")

  # Catalogo limpo
  LoggerPipelineBlock(paste(
    "Limpa o catalogo guardado pelo cliente quack, pois o no anterior pode ter rodado em outro",
    "worker e criado tabelas que este processo ainda nao enxerga"
  ))

  # Logger configurado
  LoggerPipelineBlock("Configura o logger do processo que executa a operacao")

  # Retorna ao concluir a preparacao do processo
  return(invisible(TRUE))
}
####
## Fim
#
