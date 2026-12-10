ReadPipelineSteps <- function(dirFunctions = "Funcoes"){

  ## Fases na ordem em que a BuildPipeline as junta
  buildLines <- readLines(file.path(dirFunctions, "BuildPipeline.R"), warn = FALSE)
  phaseNames <- sub(
    ".*BuildPipeline([A-Za-z]+)\\(\\).*", "\\1",
    grep("BuildPipeline[A-Za-z]+\\(\\)", buildLines, value = TRUE)
  )
  if(length(phaseNames) == 0L){
    cli_abort("Nenhuma fase encontrada em {.path {dirFunctions}}.", call = caller_env())
  }

  ## Passos de cada fase, com a etapa (##) e a descricao (#) escritas antes de cada no
  pipelineSteps <- lapply(phaseNames, function(phaseName){
    phaseLines <- readLines(
      file.path(dirFunctions, sprintf("BuildPipeline%s.R", phaseName)), warn = FALSE
    )
    stagePattern <- "^\\s*## ([A-Za-z]+): (.*)$"
    isStage <- grepl(stagePattern, phaseLines)
    isNode <- grepl("^\\s*[A-Za-z_][A-Za-z0-9_.]*\\s*=\\s*[A-Za-z_][A-Za-z0-9_.]*\\(", phaseLines)
    nodeLines <- which(isNode)
    stageText <- phaseLines[which(isStage)[cumsum(isStage)[nodeLines]]]
    descriptionLines <- phaseLines[nodeLines - 1L]
    data.frame(
      PHASE = phaseName,
      STAGE = sub(stagePattern, "\\1", stageText),
      STAGE_DESCRIPTION = sub(stagePattern, "\\2", stageText),
      STEP = sub("^\\s*([A-Za-z0-9_.]+)\\s*=.*$", "\\1", phaseLines[nodeLines]),
      STEP_FUNCTION = sub("^[^=]*=\\s*([A-Za-z0-9_.]+)\\(.*$", "\\1", phaseLines[nodeLines]),
      STEP_DESCRIPTION = ifelse(
        grepl("^\\s*# ", descriptionLines), sub("^\\s*# ", "", descriptionLines), ""
      )
    )
  })
  pipelineSteps <- do.call(rbind, pipelineSteps)

  ## Todo no precisa de etapa declarada antes dele
  if(nrow(pipelineSteps) == 0L || anyNA(pipelineSteps$STAGE)){
    cli_abort("Passos sem etapa nas fases de {.path {dirFunctions}}.", call = caller_env())
  }

  pipelineSteps
}
####
## Fim
#
