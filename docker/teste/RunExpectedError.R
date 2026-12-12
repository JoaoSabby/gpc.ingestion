RunExpectedError <- function(stepLabel, stepCall){

  ## Avalia o passo e guarda o erro, sem interromper o roteiro
  stepError <- tryCatch({stepCall; NULL}, error = function(caughtError) caughtError)

  ## O passo deveria falhar
  if(is.null(stepError)){
    stop(paste0("Passo '", stepLabel, "' deveria falhar e terminou sem erro."), call. = FALSE)
  }
  message("[OK] ", stepLabel, " falhou como esperado: ", conditionMessage(stepError))

  invisible(stepError)
}
####
## Fim
#
