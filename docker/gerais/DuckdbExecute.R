#' @title Execução de comando no DuckDB de teste
#'
#' @usage
#' DuckdbExecute(querySQL)
#'
#' @description
#' Versão de teste da função corporativa de `gpc.gerais`, usada somente no contêiner de
#' `docker/compose.yaml`. Executa um comando SQL pela conexão de
#' \code{\link{DuckdbConnection}} e devolve o número de linhas afetadas.
#'
#' @details
#' O comando é convertido para texto antes da execução, o que aceita também o objeto
#' `glue` devolvido por \code{\link{TemplateRender}}. Erros do DuckDB são repassados sem
#' alteração.
#'
#' @section Fluxo lógico:
#' 1. Valida `querySQL`.
#' 1. Executa o comando na conexão ativa.
#'
#' @section Funções chamadas:
#' \code{\link{DuckdbConnection}}, \code{\link[DBI]{dbExecute}}.
#'
#' @param querySQL Texto de comprimento 1 com um comando SQL do DuckDB.
#'
#' @returns Retorna invisivelmente o número de linhas afetadas.
#'
#' @examples
#' \dontrun{
#' DuckdbExecute("CREATE TABLE dk.main.T AS SELECT 1 AS ID")
#' }
#'
#' @seealso \code{\link{DuckdbGetQuery}}
#'
#' @references
#' DBI. \url{https://dbi.r-dbi.org/}
#'
#' @importFrom DBI dbExecute
#' @export
DuckdbExecute <- function(querySQL) {

  # Valida o comando recebido
  if (length(querySQL) != 1L || is.na(querySQL) || !nzchar(trimws(querySQL))) {
    cli::cli_abort("{.arg querySQL} deve ser um texto com um comando SQL.", call = rlang::caller_env())
  }

  # Executa o comando na conexao ativa
  invisible(DBI::dbExecute(DuckdbConnection(), as.character(querySQL)))
}
####
## Fim
#
