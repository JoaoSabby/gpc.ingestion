ReadPipelineProgress <- function(monitorPlan){

  ## Situacao de cada unidade monitorada, lida do store mais recente que casa com seu padrao
  stepNames <- monitorPlan$pipelineSteps$STEP
  unitProgress <- lapply(seq_len(nrow(monitorPlan$monitorUnits)), function(unitIndex){
    monitorUnit <- monitorPlan$monitorUnits[unitIndex, ]
    unitState <- list(
      label = monitorUnit$UNIT_LABEL,
      detail = monitorUnit$UNIT_DETAIL,
      status = "waiting",
      steps = setNames(as.list(rep("waiting", length(stepNames))), stepNames),
      elapsed = 0
    )

    ## Store com atividade desde o inicio do monitoramento
    progressFiles <- file.path(Sys.glob(monitorUnit$STORE_GLOB), "meta", "progress")
    progressFiles <- progressFiles[file.exists(progressFiles)]
    activityTimes <- file.mtime(progressFiles)
    if(length(progressFiles) == 0L || max(activityTimes) < monitorPlan$monitorStart){
      return(unitState)
    }
    storePath <- dirname(dirname(progressFiles[which.max(activityTimes)]))

    ## Ultimo estado de cada passo
    stepProgress <- tar_progress(store = storePath, fields = c("name", "progress"))
    stepProgress <- stepProgress[stepProgress$name %in% stepNames, ]
    unitState$steps[stepProgress$name] <- as.list(stepProgress$progress)
    stepStatus <- unlist(unitState$steps)
    unitState$status <- c("error", "done", "running")[which(c(
      any(stepStatus %in% c("errored", "canceled")),
      all(stepStatus %in% c("completed", "skipped")),
      TRUE
    ))[1]]

    ## Mensagem do passo que falhou
    if(unitState$status == "error"){
      stepErrors <- tar_meta(fields = c("name", "error"), store = storePath)
      stepErrors <- stepErrors$error[stepErrors$name %in% stepNames & !is.na(stepErrors$error)]
      if(length(stepErrors) > 0L){
        unitState$error <- stepErrors[[1]]
      }
    }

    ## Tempo desde a criacao do store, ou do monitoramento, ate agora ou ao ultimo registro
    startTime <- max(file.mtime(file.path(storePath, "meta")), monitorPlan$monitorStart)
    endTime <- if(unitState$status == "running") Sys.time() else max(activityTimes)
    unitState$elapsed <- max(0, as.numeric(difftime(endTime, startTime, units = "secs")))
    unitState
  })

  list(units = unitProgress)
}
####
## Fim
#
