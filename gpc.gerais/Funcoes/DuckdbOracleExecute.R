#' @title Executar comando nativo no Oracle pela extensão oracle
#'
#' @usage
#' DuckdbOracleExecute(querySQL)
#'
#' @description
#' `r lifecycle::badge("homologado")`
#'
#' Envia ao Oracle um comando ou um bloco PL/SQL pela função `oracle_execute()` da
#' extensão `oracle`, usando a conexão devolvida por `DuckdbConnection()` e o catálogo
#' `ora`.
#'
#' @details
#' O comando é passado como texto literal ao DuckDB; por isso as aspas simples do
#' comando são dobradas antes do envio. A extensão executa o comando em sessão própria
#' e faz commit ao final de cada chamada; não há transação entre chamadas. Depois de
#' DDL, a extensão limpa o cache do catálogo `ora`.
#'
#' A extensão devolve uma mensagem de texto; quando ela informa linhas afetadas
#' (`INSERT`, `UPDATE`, `DELETE`, `MERGE`), o número é extraído e devolvido.
#'
#' @section Estrutura da Função:
#' `r flow_embed(flow_view(DuckdbOracleExecute, prefix = "##", code = FALSE,
#'   narrow = TRUE), "DuckdbOracleExecute_fluxo")`
#'
#' @section Funções Chamadas:
#' `r flow_embed(flow_view_deps(DuckdbOracleExecute, max_depth = 2,
#'   show_imports = "packages", lines = FALSE), "DuckdbOracleExecute_dependencias")`
#'
#' @section Ciclo de Vida:
#' Função em estágio homologado.
#'
#' @param querySQL Vetor de caracteres de comprimento 1 com um único comando Oracle sem
#'   `;` final, ou um único bloco PL/SQL terminado em `END;`. Não pode ser `SELECT`.
#'
#' @returns Número (`double`, sem o limite de 32 bits do inteiro do R) com as linhas
#'   afetadas; `0` para DDL e blocos PL/SQL.
#'
#' @family Funções Gerais
#'
#' @seealso \code{\link{DuckdbOracleQuery}}, \code{\link{DuckdbGetQuery}}
#'
#' @references
#' Extensão oracle para DuckDB. \url{https://github.com/cofin/duckdb-oracle}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' DuckdbOracleExecute("TRUNCATE TABLE BDQ.TST_CONTA_LOAD")
#' }
#'
#' @importFrom cli cli_abort
#'
#' @export
DuckdbOracleExecute <- function(querySQL){

  ## Valida o comando recebido
  if(!is.character(querySQL) || length(querySQL) != 1L || is.na(querySQL) ||
      !nzchar(trimws(querySQL))){
    cli::cli_abort("{.arg querySQL} deve ser um texto com um comando Oracle.")
  }

  ## Envia o comando como literal do DuckDB, com as aspas simples dobradas
  resultMessage <- DuckdbGetQuery(sprintf(
    "SELECT oracle_execute('ora', '%s') AS RESULT_MESSAGE",
    gsub("'", "''", querySQL, fixed = TRUE)
  ))$RESULT_MESSAGE

  ## Extrai as linhas afetadas da mensagem; comandos sem contagem devolvem zero
  rowsText <- regmatches(resultMessage, regexpr("[0-9]+(?= rows affected)", resultMessage, perl = TRUE))
  if(length(rowsText) == 0L){
    return(0)
  }
  as.numeric(rowsText)
}
####
## Fim
#
