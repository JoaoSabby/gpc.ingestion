ReadStepDurations <- function(loadEvents, pipelineConfig){

  ## Localiza o store de cada tabela e mes

  # O store guarda so o ultimo evento da tabela no mes
  lastEvents <- loadEvents |>
    group_by(TABLE_CODE, DATA_REFERENCIA) |>
    slice_max(order_by = CREATED_AT, n = 1L, with_ties = FALSE) |>
    ungroup()

  # Store da tabela e mes, no mesmo caminho montado pelas tasks
  lastEvents <- lastEvents |>
    mutate(
      STORE_PIPELINE = file.path(
        pipelineConfig$path_store,
        TABLE_CODE,
        str_remove_all(DATA_REFERENCIA, "-")
      )
    )

  # Somente os stores ainda em disco
  lastEvents <- lastEvents |>
    filter(file.exists(file.path(STORE_PIPELINE, "meta", "meta")))

  ## Le a duracao de cada passo, na ordem em que terminou
  stepDurations <- map(
    .x = split(lastEvents, seq_row(lastEvents)),
    .f = function(lastEvent){

      # Metadados dos passos concluidos do store
      stepMeta <- tar_meta(
        fields = c("name", "type", "seconds", "time", "error"),
        store  = lastEvent$STORE_PIPELINE
      ) |>
        filter(type == "stem", !is.na(time), !is.na(seconds)) |>
        arrange(time)

      # Uma linha por passo, com os dados do evento
      eventSteps <- tibble(
        ID_DI_LOAD_EVENT = lastEvent$ID_DI_LOAD_EVENT,
        TASK_RUN_ID      = lastEvent$TASK_RUN_ID,
        TABLE_NAME       = lastEvent$TABLE_NAME,
        DATA_REFERENCIA  = lastEvent$DATA_REFERENCIA,
        STEP_ORDER       = seq_row(stepMeta),
        STEP_NAME        = stepMeta$name,
        SECONDS          = as.numeric(stepMeta$seconds),
        HAS_ERROR        = !is.na(stepMeta$error),
        .rows            = nrow(stepMeta)
      )

      # Retorna os passos do evento
      return(eventSteps)
    }
  )

  ## Empilha os passos; sem store em disco, devolve a estrutura vazia
  stepDurations <- bind_rows(
    tibble(
      ID_DI_LOAD_EVENT = character(0),
      TASK_RUN_ID      = character(0),
      TABLE_NAME       = character(0),
      DATA_REFERENCIA  = character(0),
      STEP_ORDER       = integer(0),
      STEP_NAME        = character(0),
      SECONDS          = numeric(0),
      HAS_ERROR        = logical(0)
    ),
    !!!stepDurations
  )

  # Retorna a duracao dos passos de todos os stores em disco
  return(stepDurations)
}
####
## Fim
#
