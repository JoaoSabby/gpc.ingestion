#' @title Exibição de consulta ao Oracle no teste
#'
#' @description
#' Define a função de teste `ShowOracle(queryTitle, querySQL)`, que executa uma consulta
#' nativa ao Oracle por `DuckdbOracleQuery()` e mostra o resultado como tabela no log do
#' teste.
#'
#' @details
#' Usada pelo roteiro de teste para registrar o estado das tabelas de controle.
#'
#' @references
#' Nenhuma referência verificável identificada.
#'
#' @md
#'
#' @author
#' {{< include /authors/authors.qmd >}}

ShowOracle <- function(queryTitle, querySQL){

  ## Mostra o resultado da consulta ao Oracle como tabela no log
  message("\n== ", queryTitle)
  print(DuckdbOracleQuery(querySQL), row.names = FALSE)
}
####
## Fim
#
