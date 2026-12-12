DefineLoadEvent <- function(ingestionTable){

  ## Le a origem e o motivo da task

  # Origem dos ZIPs; sem definicao, a entrada do mes corrente
  sourceKind <- ConfigGet("source_kind") %||% "CURRENT"

  # Motivo do evento; sem definicao, a carga de um mes novo
  eventReason <- ConfigGet("event_reason") %||% "NEW_MONTH"

  # Justificativa, exigida pelos motivos fora da rotina
  reasonText <- ConfigGet("reason_text") %||% NA_character_

  # Motivo de rotina: carga de mes novo ou do historico
  isRoutine <- eventReason %in% c("NEW_MONTH", "HISTORY_LOAD")

  ## Le o ultimo evento da tabela no mes
  lastLoadEvent <- Read_DI_LOAD_EVENT(
    tableCode = ingestionTable$TABLE_CODE,
    dataReferencia = ingestionTable$DATA_REFERENCIA
  )

  # Tabela com evento anterior no mes
  hasLastEvent <- nrow(lastLoadEvent) == 1L

  # Evento anterior concluido: manifesto e perfil gravados
  isComplete <- hasLastEvent && as.numeric(lastLoadEvent$IS_COMPLETE) == 1

  ## Regra 1: ultimo evento nao concluido e retomado, com os dados dele
  if(hasLastEvent && !isComplete){
    loadEvent <- ingestionTable |>
      select(TABLE_CODE, TABLE_NAME, BATCH_NUM, DATA_REFERENCIA) |>
      bind_cols(
        lastLoadEvent |>
          select(
            ID_DI_LOAD_EVENT, TASK_RUN_ID, LOAD_MODE, SOURCE_KIND, SOURCE_ZIP, EVENT_REASON,
            REASON_TEXT
          )
      )
    return(loadEvent)
  }

  ## Regra 2: mes ja carregado e motivo de rotina nao gera evento
  if(isComplete && isRoutine){
    loadEvent <- ingestionTable[0L, ]
    return(loadEvent)
  }

  ## Regra 3: novo evento

  # Identificador UUIDv7 do evento gerado no DuckDB
  loadEventId <- DuckdbGetQueryTemplate("duckdb_select_UUIDV7.sql")$ID

  # Evento novo da tabela no mes
  loadEvent <- ingestionTable |>
    select(TABLE_CODE, TABLE_NAME, BATCH_NUM, DATA_REFERENCIA) |>
    mutate(
      ID_DI_LOAD_EVENT = loadEventId,
      TASK_RUN_ID = ConfigGet("event_run_id"),
      LOAD_MODE = ingestionTable$LOAD_MODE,
      SOURCE_KIND = sourceKind,
      SOURCE_ZIP = ingestionTable$SOURCE_ZIP,
      EVENT_REASON = eventReason,
      REASON_TEXT = reasonText
    )

  # Retorna o evento a processar
  return(loadEvent)
}
####
## Fim
#
