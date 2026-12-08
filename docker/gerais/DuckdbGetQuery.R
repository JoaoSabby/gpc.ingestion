#' @title Consulta ao DuckDB de teste
#'
#' @usage
#' DuckdbGetQuery(querySQL)
#'
#' @description
#' Versão de teste da função corporativa de `gpc.gerais`, usada somente no contêiner de
#' `docker/compose.yaml`. Executa uma consulta SQL pela conexão de
#' \code{\link{DuckdbConnection}} e devolve o resultado.
#'
#' @details
#' O comando é convertido para texto antes da execução, o que aceita também o objeto
#' `glue` devolvido por \code{\link{TemplateRender}}. Erros do DuckDB são repassados sem
#' alteração.
#'
#' @section Fluxo lógico:
#' 1. Valida `querySQL`.
#' 1. Executa a consulta na conexão ativa.
#'
#' @section Funções chamadas:
#' \code{\link{DuckdbConnection}}, \code{\link[DBI]{dbGetQuery}}.
#'
#' @param querySQL Texto de comprimento 1 com uma consulta SQL do DuckDB.
#'
#' @returns `data.frame` com o resultado da consulta.
#'
#' @examples
#' \dontrun{
#' DuckdbGetQuery("SELECT current_database() AS CATALOGO")
#' }
#'
#' @seealso \code{\link{DuckdbExecute}}
#'
#' @references
#' DBI. \url{https://dbi.r-dbi.org/}
#'
#' @importFrom DBI dbGetQuery
#' @export
DuckdbGetQuery <- function(querySQL) {

  # Valida o comando recebido
  if (length(querySQL) != 1L || is.na(querySQL) || !nzchar(trimws(querySQL))) {
    cli::cli_abort("{.arg querySQL} deve ser um texto com um comando SQL.", call = rlang::caller_env())
  }

  # Executa a consulta na conexao ativa
  DBI::dbGetQuery(DuckdbConnection(), as.character(querySQL))
}
####
## Fim
#
