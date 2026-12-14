#' @title Execução de um passo que deve falhar
#'
#' @description
#' Define a função de teste `RunExpectedError(stepLabel, stepCall)`, que avalia um passo
#' do roteiro, exige que ele falhe e devolve o erro capturado, sem interromper o roteiro.
#'
#' @details
#' Passo que termina sem erro interrompe o roteiro com mensagem. O erro esperado é
#' informado no console.
#'
#' @references
#' Nenhuma referência verificável identificada.
#'
#' @md
#'
#' @author
#' {{< include /authors/authors.qmd >}}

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
