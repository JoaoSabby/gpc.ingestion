ShowOracle <- function(queryTitle, querySQL){

  ## Mostra o resultado da consulta ao Oracle como tabela no log
  message("\n== ", queryTitle)
  print(DuckdbOracleQuery(querySQL), row.names = FALSE)
}
####
## Fim
#
