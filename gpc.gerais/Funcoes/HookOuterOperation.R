HookOuterOperation <- function(nodeCommand){

  ## Identifica a chamada da funcao do no
  nodeCall <- substitute(nodeCommand)

  ## Executa a chamada com o registro de erro no log e a telemetria em volta
  nodeResult <- eval(bquote(LogNodeRun(LogNodeError(.(nodeCall)))), parent.frame())

  # Retorna o valor devolvido pela funcao do no
  return(nodeResult)
}
####
## Fim
#
