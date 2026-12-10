BuildPipeline <- function(){

  ## Junta as fases na ordem do processo
  pipeline <- list(
    BuildPipelineBegin(),
    BuildPipelineExtraction(),
    BuildPipelinePreparation(),
    BuildPipelineLoading(),
    BuildPipelineFinish()
  )

  ## Aplica a telemetria em todos os nos e retorna o pipeline completo
  return(tar_hook_outer(targets = pipeline, hook = LogNodeRun(.x)))
}
####
## Fim
#
