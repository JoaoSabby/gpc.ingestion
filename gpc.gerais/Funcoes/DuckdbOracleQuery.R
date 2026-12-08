#' @title Executar consulta nativa no Oracle pela extensão oracle
#'
#' @usage
#' DuckdbOracleQuery(querySQL)
#'
#' @description
#' Executa um `SELECT` nativo do Oracle pela função `oracle_query()` da extensão
#' `oracle` e devolve o resultado como data frame.
#'
#' @param querySQL Vetor de caracteres de comprimento 1 com uma consulta Oracle sem `;`
#'   final.
#'
#' @details
#' Usada para consultas que precisam da sintaxe ou do dicionário do Oracle (por exemplo,
#' `ALL_TAB_COLS`). A consulta vai como texto literal ao DuckDB; as aspas simples são
#' dobradas antes do envio. Colunas `NUMBER` sem precisão chegam como `DOUBLE`.
#'
#' @section Fluxo lógico:
#' 1. Valida `querySQL`.
#' 1. Dobra as aspas simples e monta `SELECT * FROM oracle_query('ora', ...)`.
#' 1. Executa pela `DuckdbGetQuery()`.
#'
#' @section Estrutura da função:
#' `r flow_embed(
#'   flow_view(DuckdbOracleQuery, prefix = "#", code = FALSE, narrow = TRUE),
#'   "DuckdbOracleQuery_fluxo"
#' )`
#'
#' @section Funções chamadas:
#' `r flow_embed(
#'   flow_view_deps(
#'     DuckdbOracleQuery, max_depth = 2, show_imports = "packages", lines = FALSE
#'   ),
#'   "DuckdbOracleQuery_dependencias"
#' )`
#'
#' @returns Data frame com o resultado da consulta.
#'
#' @examples
#' \dontrun{
#' DuckdbOracleQuery("SELECT COUNT(*) AS N FROM BDQ.TST_CONTA")
#' }
#'
#' @seealso \code{\link{DuckdbOracleExecute}}, \code{\link{DuckdbGetQuery}}
#'
#' @references
#' Extensão oracle para DuckDB. \url{https://github.com/cofin/duckdb-oracle}
#'
#' @importFrom cli cli_abort
#' @export
DuckdbOracleQuery <- function(querySQL) {

  # Valida a consulta recebida
  if (!is.character(querySQL) || length(querySQL) != 1L || is.na(querySQL) ||
      !nzchar(trimws(querySQL))) {
    cli::cli_abort("{.arg querySQL} deve ser um texto com uma consulta Oracle.")
  }

  # Executa a consulta nativa, com as aspas simples dobradas
  DuckdbGetQuery(sprintf(
    "SELECT * FROM oracle_query('ora', '%s')",
    gsub("'", "''", querySQL, fixed = TRUE)
  ))
}
####
## Fim
#
