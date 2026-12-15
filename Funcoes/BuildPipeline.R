#' @title Montar o pipeline completo de uma tabela em um mês
#'
#' @usage
#' BuildPipeline()
#'
#' @description
#' Junta as cinco fases do pipeline de ingestão, na ordem do processo, e aplica a todos
#' os nós os ganchos de preparo do worker, de registro de erro e de telemetria.
#'
#' @details
#' As fases são, nesta ordem: \code{\link{BuildPipelineVerification}},
#' \code{\link{BuildPipelineExtraction}}, \code{\link{BuildPipelinePreparation}},
#' \code{\link{BuildPipelineIntegration}} e \code{\link{BuildPipelineConclusion}}.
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
    # Grava o plano do monitor e confere as dependencias: ZIP, TXT e layout no ZIP, arquivo
    # repetido e tabela no Oracle
    BuildPipelineVerification(),
    # Cria o schema de trabalho, extrai do ZIP o TXT e o layout, registra a entrega e carrega a
    # tabela tipada
    BuildPipelineExtraction(),
    # Valida o arquivo importado e enriquece a tabela
    BuildPipelinePreparation(),
    # Valida na _STAGE do Oracle, publica auditoria e perfil, insere na oficial e sela a carga
    BuildPipelineIntegration(),
    # Conclui o manifesto e apaga o TXT, o schema de trabalho e a _STAGE
    BuildPipelineConclusion()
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
