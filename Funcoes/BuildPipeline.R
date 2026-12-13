BuildPipeline <- function(){

  ## Junta as fases na ordem do processo
  pipeline <- list(
    # Confere as dependencias: ZIP, TXT e layout no ZIP, arquivo repetido e tabela no Oracle
    BuildPipelineVerification(),
    # Extrai do ZIP o TXT e o layout e carrega a tabela bruta
    BuildPipelineExtraction(),
    # Limpa, valida, conforma, enriquece e perfila a tabela
    BuildPipelinePreparation(),
    # Grava a tabela final na _STAGE do Oracle, insere na tabela oficial e sela a carga
    BuildPipelineIntegration(),
    # Publica o manifesto e apaga as tabelas de trabalho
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
