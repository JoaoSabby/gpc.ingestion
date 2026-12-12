BuildPipeline <- function(){

  ## Junta as fases na ordem do processo
  pipeline <- list(
    BuildPipelineBegin(),
    BuildPipelineExtraction(),
    BuildPipelinePreparation(),
    BuildPipelineLoading(),
    BuildPipelineFinish()
  )

  ## Limpa o catalogo guardado pelo cliente quack antes de cada no, pois o no anterior pode ter
  ## rodado em outro worker e criado tabelas que este processo ainda nao enxerga
  pipeline <- tar_hook_before(
    targets = pipeline,
    hook    = DuckdbClearCache()
  )

  ## Aplica a telemetria em todos os nos
  pipeline <- tar_hook_outer(
    targets = pipeline,
    hook    = LogNodeRun(.x)
  )

  # Retorna o pipeline completo para o _targets.R
  return(pipeline)
}
####
## Fim
#
