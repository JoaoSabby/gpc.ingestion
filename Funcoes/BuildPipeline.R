BuildPipeline <- function(){

  ## Junta as fases na ordem do processo
  pipeline <- list(
    # Confere as dependencias: ZIP, TXT e layout no ZIP, arquivo repetido e tabela no Oracle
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
