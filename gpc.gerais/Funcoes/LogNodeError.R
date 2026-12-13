LogNodeError <- function(nodeCommand){

  ## Identifica a chamada da funcao do no, para o log registrar o passo que falhou
  nodeCall <- substitute(nodeCommand)

  ## Avalia o comando do no e registra no log o erro que o interromper, sem trata-lo
  nodeResult <- tryCatch(
    expr  = nodeCommand,
    error = function(nodeError){

      # Registra o erro com o passo e a mensagem completa, inclusive a causa
      log_error(
        ERROR_MESSAGE = conditionMessage(nodeError),
        .topcall      = nodeCall
      )

      # Repassa o mesmo erro ao targets
      stop(nodeError)
    }
  )

  # Retorna o valor devolvido pelo comando do no
  return(nodeResult)
}
####
## Fim
#
