# Mostra o tempo de cada no (metadados do targets) e dos blocos mais demorados (log JSON Lines
# do pipeline) de cada tabela carregada no mes, para a analise de desempenho
ShowPipelineTiming <- function(dataReferencia, rowCount){

  ## Stores das tabelas do mes
  pipelineStores <- list.dirs(
    path = file.path(ConfigGet("path_store"), stri_replace_all_fixed(dataReferencia, "-", "")),
    recursive = FALSE
  )

  ## Tempo de cada no, em segundos, por tabela
  nodeTimes <- map(
    .x = pipelineStores,
    .f = function(pipelineStore){
      # Segundos de cada no registrados pelo targets
      storeTimes <- tar_meta(
        fields = seconds,
        store = pipelineStore
      ) |>
        filter(!is.na(seconds)) |>
        transmute(
          TABLE_NAME = basename(pipelineStore),
          NODE = name,
          SECONDS = seconds
        )

      # Retorna os tempos dos nos da tabela
      return(storeTimes)
    }
  ) |>
    list_rbind()

  ## Registros do log de cada tabela: instante, processo, operacao e bloco
  blockRecords <- map(
    .x = pipelineStores,
    .f = function(pipelineStore){
      # Registros JSON do log do pipeline; dois workers que gravam ao mesmo tempo podem
      # deixar dois registros na mesma linha, separados aqui
      logLines <- readLines(
        con = file.path(pipelineStore, "logger", "pipeline.log"),
        warn = FALSE
      ) |>
        stri_split_regex(pattern = '(?<=\\})(?=\\{"LOG_TIME")') |>
        unlist()

      # Registros que sao JSON valido; a gravacao concorrente pode deixar linha vazia ou cortada
      isValidRecord <- map_lgl(
        .x = logLines,
        .f = validate
      )

      # Mostra quantos registros a gravacao concorrente estragou
      message(
        basename(pipelineStore), ": ", sum(!isValidRecord), " registro(s) do log fora do JSON"
      )
      logLines <- logLines[isValidRecord]

      # Campos usados de cada registro, na ordem do arquivo
      storeRecords <- map(
        .x = logLines,
        .f = function(logLine){
          # Registro do log
          logRecord <- fromJSON(logLine)

          # Campos do registro; registro sem bloco fica sem descricao
          recordFields <- tibble(
            LOG_TIME = logRecord$LOG_TIME,
            PROCESS_ID = logRecord$PROCESS_ID,
            OPERATION = logRecord$OPERATION %||% NA_character_,
            BLOCK = logRecord$BLOCK %||% NA_character_
          )

          # Retorna os campos do registro
          return(recordFields)
        }
      ) |>
        list_rbind() |>
        mutate(TABLE_NAME = basename(pipelineStore))

      # Retorna os registros da tabela
      return(storeRecords)
    }
  ) |>
    list_rbind()

  ## Duracao de cada bloco: ate o registro seguinte do mesmo processo e da mesma operacao
  blockTimes <- blockRecords |>
    mutate(LOG_TIME = ymd_hms(LOG_TIME)) |>
    group_by(TABLE_NAME, PROCESS_ID) |>
    mutate(
      NEXT_OPERATION = lead(OPERATION),
      SECONDS = as.numeric(lead(LOG_TIME)) - as.numeric(LOG_TIME)
    ) |>
    ungroup() |>
    filter(
      !is.na(BLOCK),
      OPERATION == NEXT_OPERATION
    ) |>
    group_by(TABLE_NAME, OPERATION, BLOCK) |>
    summarise(
      SECONDS = sum(SECONDS),
      .groups = "drop"
    )

  ## Mostra os tempos no log do teste
  message("\n#### Tempos do mes ", dataReferencia, ", ", rowCount, " linhas nas tabelas de volume")

  # Tempo total e dos nos mais demorados de cada tabela
  print(
    nodeTimes |>
      group_by(TABLE_NAME) |>
      summarise(
        PIPELINE_SECONDS = sum(SECONDS),
        .groups = "drop"
      ),
    n = Inf
  )
  print(
    nodeTimes |>
      group_by(TABLE_NAME) |>
      slice_max(
        order_by = SECONDS,
        n = 12L
      ) |>
      ungroup(),
    n = Inf
  )

  # Blocos mais demorados de cada tabela, com resolucao de um segundo do log, um por linha
  slowBlocks <- blockTimes |>
    filter(SECONDS > 0) |>
    group_by(TABLE_NAME) |>
    slice_max(
      order_by = SECONDS,
      n = 12L
    ) |>
    ungroup()
  writeLines(paste(
    slowBlocks$TABLE_NAME,
    slowBlocks$SECONDS,
    slowBlocks$OPERATION,
    slowBlocks$BLOCK,
    sep = " | "
  ))

  # Retorna os tempos dos nos
  return(invisible(nodeTimes))
}
####
## Fim
#
