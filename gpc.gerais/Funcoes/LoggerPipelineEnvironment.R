LoggerPipelineEnvironment <- function(){

  ## Registra somente dentro de um pipeline em execucao, onde o logger esta configurado
  if(!tar_active()){
    return(FALSE)
  }

  ## Le o ambiente de execucao

  # Funcao do no que pediu o registro
  operationName <- deparse1(sys.call(-1L)[[1L]])

  # Lancamento do R, sessao e versao dos bancos
  sessionEnvironment <- SessionInfo()

  ## Grava o registro do ambiente; uma falha na gravacao avisa e o processo segue
  tryCatch(
    expr = exec(
      log_info,
      OPERATION = operationName,
      !!!sessionEnvironment
    ),
    error = function(loggerError){
      cli_warn("Falha ao gravar o registro do ambiente no log: {conditionMessage(loggerError)}")
    }
  )

  # Retorna ao concluir o registro
  return(invisible(TRUE))
}
####
## Fim
#
