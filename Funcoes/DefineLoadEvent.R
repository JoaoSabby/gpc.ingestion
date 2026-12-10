DefineLoadEvent <- function(lastLoadEvent, loadUnit, sourceKind, eventReason, reasonText,
                            taskRunId){

  ## Valida o motivo e a justificativa
  eventReasons <- c(
    "NEW_MONTH", "HISTORY_LOAD", "SOURCE_CORRECTED", "LOAD_DEFECT", "LAYOUT_CHANGED",
    "AUDIT_REQUEST"
  )
  if(!isTRUE(eventReason %in% eventReasons)){
    cli_abort("{.arg eventReason} deve ser um de {.val {eventReasons}}.", call = caller_env())
  }
  isRoutine <- eventReason %in% c("NEW_MONTH", "HISTORY_LOAD")
  hasText <- is.character(reasonText) && length(reasonText) == 1L && nzchar(trimws(reasonText))
  if(!isRoutine && !hasText){
    cli_abort("O motivo {.val {eventReason}} exige {.arg reasonText}.", call = caller_env())
  }

  ## Dados comuns da tabela e do mes
  hasLast <- nrow(lastLoadEvent) == 1L
  isComplete <- hasLast && as.numeric(lastLoadEvent$IS_COMPLETE) == 1
  unitFields <- list(
    TABLE_CODE = loadUnit$TABLE_CODE,
    TABLE_NAME = loadUnit$TABLE_NAME,
    BATCH_NUM = as.integer(loadUnit$BATCH_NUM),
    DATA_REFERENCIA = as.Date(loadUnit$DATA_REFERENCIA)
  )

  ## Regra 1: ultimo evento nao concluido (sem manifesto e perfil) e retomado
  if(hasLast && !isComplete){
    return(c(unitFields, list(
      ID_DI_LOAD_EVENT = lastLoadEvent$ID_DI_LOAD_EVENT,
      TASK_RUN_ID = lastLoadEvent$TASK_RUN_ID,
      LOAD_MODE = lastLoadEvent$LOAD_MODE,
      SOURCE_KIND = lastLoadEvent$SOURCE_KIND,
      SOURCE_ZIP = lastLoadEvent$SOURCE_ZIP,
      EVENT_REASON = lastLoadEvent$EVENT_REASON,
      REASON_TEXT = lastLoadEvent$REASON_TEXT,
      IS_NEW = FALSE
    )))
  }

  ## Regra 2: mes ja carregado e motivo de rotina nao gera evento
  if(isComplete && isRoutine){
    return(NULL)
  }

  ## Regra 3: novo evento
  c(unitFields, list(
    ID_DI_LOAD_EVENT = GenerateUUIDv7(),
    TASK_RUN_ID = taskRunId,
    LOAD_MODE = loadUnit$LOAD_MODE,
    SOURCE_KIND = sourceKind,
    SOURCE_ZIP = loadUnit$SOURCE_ZIP,
    EVENT_REASON = eventReason,
    REASON_TEXT = if(hasText) trimws(reasonText) else NA_character_,
    IS_NEW = TRUE
  ))
}
####
## Fim
#
