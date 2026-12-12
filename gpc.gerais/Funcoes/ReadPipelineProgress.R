ReadPipelineProgress <- function(monitorPlan){

  ## Le a situacao de cada unidade monitorada no seu store

  # Passos do pipeline, na ordem
  stepNames <- monitorPlan$pipelineSteps$STEP

  # Uma situacao por unidade
  unitProgress <- map(
    .x = split(monitorPlan$monitorUnits, seq_row(monitorPlan$monitorUnits)),
    .f = function(monitorUnit){

      # Situacao inicial: todos os passos aguardando
      unitState <- list(
        label   = monitorUnit$UNIT_LABEL,
        detail  = monitorUnit$UNIT_DETAIL,
        status  = "waiting",
        steps   = set_names(as.list(rep("waiting", length(stepNames))), stepNames),
        elapsed = 0
      )

      # Arquivo de progresso do store da unidade
      progressFile <- file.path(monitorUnit$STORE_PIPELINE, "meta", "progress")

      # Store com atividade desde o inicio do monitoramento
      isActive <- file.exists(progressFile) &&
        file.mtime(progressFile) >= monitorPlan$monitorStart

      # Sem atividade, a unidade continua aguardando
      if(!isActive){
        return(unitState)
      }

      # Ultimo estado de cada passo
      stepProgress <- tar_progress(
        store  = monitorUnit$STORE_PIPELINE,
        fields = c("name", "progress")
      ) |>
        filter(name %in% stepNames)

      # Situacao dos passos lidos
      unitState$steps[stepProgress$name] <- as.list(stepProgress$progress)

      # Situacao de cada passo em vetor
      stepStatus <- unlist(unitState$steps)

      # Algum passo com erro ou cancelado
      hasError <- any(stepStatus %in% c("errored", "canceled"))

      # Todos os passos concluidos ou pulados
      isDone <- all(stepStatus %in% c("completed", "skipped"))

      # Situacao da unidade: erro, concluida ou em execucao
      unitState$status <- fcase(
        hasError, "error",
        isDone, "done",
        default = "running"
      )

      # Mensagem do primeiro passo que falhou
      stepErrors <- tar_meta(
        fields = c("name", "error"),
        store  = monitorUnit$STORE_PIPELINE
      ) |>
        filter(name %in% stepNames, !is.na(error))

      # Passo com mensagem de erro no store
      hasStepError <- nrow(stepErrors) > 0L

      # Leva a mensagem quando a unidade falhou
      if(hasError && hasStepError){
        unitState$error <- stepErrors$error[[1L]]
      }

      # Inicio: criacao do store ou inicio do monitoramento, o que for mais recente
      startTime <- max(
        file.mtime(file.path(monitorUnit$STORE_PIPELINE, "meta")),
        monitorPlan$monitorStart
      )

      # Fim: ultimo registro do store; em execucao, o instante atual
      endTime <- file.mtime(progressFile)

      # Em execucao, o fim e o instante atual
      if(unitState$status == "running"){
        endTime <- Sys.time()
      }

      # Tempo decorrido em segundos
      unitState$elapsed <- max(0, as.numeric(difftime(endTime, startTime, units = "secs")))

      # Retorna a situacao da unidade
      return(unitState)
    }
  )

  # Monta a situacao de todas as unidades
  monitorProgress <- list(units = unname(unitProgress))

  # Retorna a situacao das unidades
  return(monitorProgress)
}
####
## Fim
#
