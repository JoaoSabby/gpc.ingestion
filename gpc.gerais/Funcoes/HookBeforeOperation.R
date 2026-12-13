HookBeforeOperation <- function(){

  ## Resolve os nomes repetidos entre os pacotes no processo do worker
  source("/soft/bdq/link/ufrgs/gpc.gerais/Sources/ResolveFunctionNameConflict.R")

  ## Define o driver padrao do Db para leitura do Oracle, pois o worker nao herda as options
  options(oracle_r = "duckdb_oraduck")

  ## Limpa o catalogo guardado pelo cliente quack, pois o no anterior pode ter rodado em outro
  ## worker e criado tabelas que este processo ainda nao enxerga
  DuckdbClearCache()

  ## Configura o logger do processo que executa a operacao
  StartLoggerOperation()

  # Retorna ao concluir a preparacao do processo
  return(invisible(TRUE))
}
####
## Fim
#
