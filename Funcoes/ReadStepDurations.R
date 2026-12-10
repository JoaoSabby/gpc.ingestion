ReadStepDurations <- function(loadEvents, pipelineConfig){

  ## Store do targets de cada evento que ainda esta em disco
  storePaths <- file.path(
    pipelineConfig$path_store, loadEvents$TABLE_CODE,
    format(as.Date(loadEvents$DATA_REFERENCIA), "%Y%m"), loadEvents$ID_DI_LOAD_EVENT, "_targets"
  )
  eventIndexes <- which(file.exists(file.path(storePaths, "meta", "meta")))

  ## Duracao de cada passo, na ordem em que terminou
  stepDurations <- lapply(eventIndexes, function(eventIndex){
    stepMeta <- tar_meta(
      fields = c("type", "seconds", "time", "error"),
      store = storePaths[eventIndex]
    )
    stepMeta <- stepMeta[
      stepMeta$type == "stem" & !is.na(stepMeta$time) & !is.na(stepMeta$seconds), , drop = FALSE
    ]
    stepMeta <- stepMeta[order(stepMeta$time), , drop = FALSE]
    data.frame(
      ID_DI_LOAD_EVENT = rep(loadEvents$ID_DI_LOAD_EVENT[eventIndex], nrow(stepMeta)),
      TASK_RUN_ID = rep(loadEvents$TASK_RUN_ID[eventIndex], nrow(stepMeta)),
      TABLE_NAME = rep(loadEvents$TABLE_NAME[eventIndex], nrow(stepMeta)),
      DATA_REFERENCIA = rep(loadEvents$DATA_REFERENCIA[eventIndex], nrow(stepMeta)),
      STEP_ORDER = seq_len(nrow(stepMeta)),
      STEP_NAME = stepMeta$name,
      SECONDS = as.numeric(stepMeta$seconds),
      HAS_ERROR = !is.na(stepMeta$error)
    )
  })

  ## Sem store em disco, devolve a estrutura vazia
  emptyDurations <- data.frame(
    ID_DI_LOAD_EVENT = character(0), TASK_RUN_ID = character(0), TABLE_NAME = character(0),
    DATA_REFERENCIA = character(0), STEP_ORDER = integer(0), STEP_NAME = character(0),
    SECONDS = numeric(0), HAS_ERROR = logical(0)
  )
  do.call(rbind, c(list(emptyDurations), stepDurations))
}
####
## Fim
#
