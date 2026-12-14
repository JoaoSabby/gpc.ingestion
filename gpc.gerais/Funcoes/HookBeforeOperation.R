HookBeforeOperation <- function(){

  ## Resolve os nomes repetidos entre os pacotes no processo do worker
  source("/soft/bdq/link/ufrgs/gpc.gerais/Sources/ResolveFunctionNameConflict.R")

  ## Limpa o catalogo guardado pelo cliente quack, pois o no anterior pode ter rodado em outro
  ## worker e criado tabelas que este processo ainda nao enxerga
  DuckdbClearCache()

  ## Configura o logger do processo que executa a operacao
  LoggerPipelineStart()

  ## Registra os blocos deste hook, depois do logger configurado para o no

  # Conflitos resolvidos
  LoggerPipelineBlock("Resolve os nomes repetidos entre os pacotes no processo do worker")

  # Catalogo limpo
  LoggerPipelineBlock(paste(
    "Limpa o catalogo guardado pelo cliente quack, pois o no anterior pode ter rodado em outro",
    "worker e criado tabelas que este processo ainda nao enxerga"
  ))

  # Logger configurado
  LoggerPipelineBlock("Configura o logger do processo que executa a operacao")

  # Retorna ao concluir a preparacao do processo
  return(invisible(TRUE))
}
####
## Fim
#
