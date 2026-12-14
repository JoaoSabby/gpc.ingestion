LoggerPipelineQuery <- function(...){

  ## Registra somente dentro de um pipeline em execucao, onde o logger esta configurado
  if(!tar_active()){
    return(FALSE)
  }

  ## Identifica a funcao do pipeline que executou o SQL

  # Funcoes na pilha de chamadas, da mais externa para a mais interna
  callNames <- map_chr(
    .x = as.list(sys.calls()),
    .f = function(stackCall) deparse1(stackCall[[1L]])
  )

  # Funcoes do projeto, fora das familias de acesso ao banco, de log e de hooks
  isOperation <- str_detect(callNames, "^[A-Z][A-Za-z0-9_]*$") &
    !str_detect(callNames, "^(Duckdb|Db|LoggerPipeline|Template|Hook)")

  # Funcao mais interna entre elas
  operationName <- last(callNames[isOperation], default = "")

  ## Grava o registro do SQL; uma falha na gravacao avisa e o processo segue
  tryCatch(
    expr = log_info(
      OPERATION = operationName,
      ...
    ),
    error = function(loggerError){
      cli_warn("Falha ao gravar o registro do SQL no log: {conditionMessage(loggerError)}")
    }
  )

  # Retorna ao concluir o registro
  return(invisible(TRUE))
}
####
## Fim
#
