#' @title Montar o pipeline completo de uma tabela em um mês
#'
#' @usage
#' BuildPipeline()
#'
#' @description
#' Junta as sete fases do pipeline de ingestão, na ordem do processo, e aplica a todos
#' os nós os ganchos de preparo do worker, de registro de erro e de telemetria.
#'
#' @details
#' As fases são, nesta ordem: \code{\link{BuildPipelineSetup}},
#' \code{\link{BuildPipelineAcquisition}}, \code{\link{BuildPipelineContract}},
#' \code{\link{BuildPipelineStaging}}, \code{\link{BuildPipelineValidation}},
#' \code{\link{BuildPipelinePublication}} e \code{\link{BuildPipelineTeardown}}.
#'
#' Os ganchos são aplicados em ordem obrigatória:
#'
#' 1. `tar_hook_outer()` envolve o comando de cada nó com
#'    \code{\link{HookOuterOperation}} (registro de erro e telemetria).
#' 1. `tar_hook_before()` insere \code{\link{HookBeforeOperation}} antes do comando,
#'    para que o preparo do worker (conflitos, cache do Quack e logger) rode antes do
#'    envoltório.
#'
#' É a única chamada do `_targets.R` depois do `tar_option_set()`.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(BuildPipeline, code = FALSE), "BuildPipeline")`
#'
#' @return Lista de objetos de target do `targets`, com os ganchos aplicados.
#'
#' @seealso \code{\link[tarchetypes]{tar_hook_outer}},
#'   \code{\link[tarchetypes]{tar_hook_before}}, \code{\link{RunPipeline}}
#'
#' @references
#' Landau, W. M. (2021). The targets R package: a dynamic Make-like function-oriented
#' pipeline toolkit for reproducibility and high-performance computing. Journal of Open
#' Source Software, 6(57), 2959. \url{https://doi.org/10.21105/joss.02959}
#'
#' The targets R Package User Manual. \url{https://books.ropensci.org/targets/}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' # Em _targets.R
#' BuildPipeline()
#' }
#'
#' @export
BuildPipeline <- function(){

  ## Junta as fases na ordem do processo
  pipeline <- list(
    # Grava o plano do monitor, confere ZIP, tabela de destino e particao ja carregada, cria o
    # schema de trabalho e abre o manifesto
    BuildPipelineSetup(),
    # Confere o hash do ZIP, extrai o TXT e o layout e le o layout
    BuildPipelineAcquisition(),
    # Le o dicionario da tabela de destino e compoe o mapeamento das colunas e a chave unica
    BuildPipelineContract(),
    # Carrega o TXT e converte as colunas nos tipos da carga
    BuildPipelineStaging(),
    # Aponta erros de leitura, conversao, mes e chave repetida e confere as contagens
    BuildPipelineValidation(),
    # Valida na _STAGE, grava a auditoria, insere, reconcilia, sela, coleta estatisticas e
    # grava o perfil
    BuildPipelinePublication(),
    # Fecha o manifesto, apaga o que a carga criou e gera o Ingestion Report
    BuildPipelineTeardown()
  )

  ## Envolve a funcao de cada no com o registro de erro no log e a telemetria; aplicado
  ## primeiro para que o preparo do worker rode antes do envoltorio
  pipeline <- tar_hook_outer(
    targets = pipeline,
    hook = HookOuterOperation(.x)
  )

  ## Prepara o processo do worker antes de cada no
  pipeline <- tar_hook_before(
    targets = pipeline,
    hook = HookBeforeOperation()
  )

  # Retorna o pipeline completo para o _targets.R
  return(pipeline)
}
####
## Fim
#
