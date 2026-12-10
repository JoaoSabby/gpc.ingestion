RunExpectedError <- function(stepLabel, stepCall){

  ## Avalia o passo e guarda o erro, sem interromper o roteiro
  stepError <- tryCatch({stepCall; NULL}, error = function(caughtError) caughtError)

  ## O passo deveria falhar
  if(is.null(stepError)){
    stop(sprintf("Passo '%s' deveria falhar e terminou sem erro.", stepLabel), call. = FALSE)
  }
  message(sprintf("[OK] %s falhou como esperado: %s", stepLabel, conditionMessage(stepError)))

  invisible(stepError)
}
####
## Fim
#
