#' @title Envolver uma Consulta do dbplyr num SELECT com Hints do Oracle
#'
#' @usage
#' DbHints(lazyTable, hints)
#'
#' @description
#' Recebe uma tabela preguiçosa do \pkg{dbplyr} e devolve outra, na mesma conexão, cuja
#' consulta é a original envolvida por um `SELECT` com os hints do otimizador do Oracle.
#' Nenhuma linha é lida: a consulta só é executada no `collect()`, `DbCollect()` ou
#' `DbPull()`.
#'
#' @details
#' A função gera o SQL da consulta com `sql_render()` e monta:
#'
#' ```sql
#' SELECT /*+ <hints> */ * FROM (
#'   <consulta do dbplyr>
#' )
#' ```
#'
#' Os elementos de `hints` são unidos por um espaço. O resultado volta como
#' `tbl(remote_con(lazyTable), sql(...))`, de modo que a conexão é a mesma da consulta
#' de origem.
#'
#' ::: {.callout-important}
#' **Posição na sequência:** `DbHints()` é a última chamada antes do `collect()`,
#' `DbCollect()`, `DbPull()` ou de uma função que grava a partir da consulta. Um verbo
#' do \pkg{dplyr} aplicado depois dela faz o \pkg{dbplyr} colocar o `SELECT` com os hints
#' dentro de uma subconsulta, onde parte dos hints deixa de valer.
#' :::
#'
#' ::: {.callout-note}
#' **Hints que citam tabela:** os hints de instrução (`PARALLEL(n)`, `NO_MONITOR`,
#' `RESULT_CACHE`, `DYNAMIC_SAMPLING(n)`, `GATHER_PLAN_STATISTICS`, `OPT_PARAM`) valem
#' direto no `SELECT` externo. Hints que citam uma tabela da consulta interna (`FULL`,
#' `NO_INDEX`, `INDEX_FFS`, `USE_HASH`, `LEADING`) precisam da forma global, com o alias
#' da subconsulta ou o nome do bloco (`FULL(@SEL$2 TABELA)`); sem isso, o Oracle ignora o
#' hint sem erro.
#' :::
#'
#' Em consulta do DuckDB, o bloco `/*+ ... */` é apenas um comentário e não muda o
#' resultado.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(DbHints, code = FALSE), "DbHints")`
#'
#' @param lazyTable Tabela preguiçosa do \pkg{dbplyr} (`tbl_lazy`), em geral vinda da
#'   `Db()` seguida de verbos do \pkg{dplyr}.
#' @param hints Vetor de texto com um ou mais hints, sem os delimitadores `/*+` e `*/`
#'   (por exemplo, `c("PARALLEL(4)", "NO_MONITOR")`). Vetor vazio, `NA` ou texto vazio
#'   interrompe com erro.
#'
#' @return Objeto `tbl_lazy` do \pkg{dbplyr} sobre a consulta com hints, na mesma conexão
#'   de `lazyTable`.
#'
#' @seealso `Db()`, `DbCollect()`, `DbPull()`, \code{\link[dbplyr]{sql_render}},
#'   \code{\link[dbplyr]{remote_con}}, \code{\link[dplyr]{tbl}}
#'
#' @references
#' Oracle Database SQL Language Reference 19c: Comments and Hints.
#' \url{https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/Comments.html}
#'
#' Oracle Database SQL Tuning Guide 19c: Influencing the Optimizer.
#' \url{https://docs.oracle.com/en/database/oracle/oracle-database/19/tgsql/influencing-the-optimizer.html}
#'
#' dbplyr: geração de SQL a partir de tabelas remotas.
#' \url{https://dbplyr.tidyverse.org/reference/sql_build.html}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' # Leitura paralela da auditoria de uma tabela
#' Db("DI_INGEST_AUDIT", exibirTabela = FALSE) |>
#'   filter(TABLE_CODE == "TST001") |>
#'   DbHints(c("PARALLEL(4)", "NO_MONITOR")) |>
#'   DbCollect()
#' }
#'
#' @export
DbHints <- function(lazyTable, hints){

  ## Valida os hints recebidos
  if(!is.character(hints) || (length(hints) == 0L) || any(is.na(hints) | (hints == ""))){
    cli_abort("{.arg hints} deve ser um texto com pelo menos um hint.", call = caller_env())
  }

  ## Envolve a consulta do dbplyr num SELECT com os hints; chamada no fim da sequencia,
  ## antes do collect, porque um verbo depois dela coloca os hints numa subconsulta

  # SQL da consulta preguicosa
  querySql <- sql_render(lazyTable)

  # Hints separados por espaco
  hintsText <- paste(
    hints,
    collapse = " "
  )

  # Consulta envolvida pelo SELECT com os hints
  hintedSql <- sql(paste0("SELECT /*+ ", hintsText, " */ * FROM (", querySql, ")"))

  # Tabela preguicosa sobre a consulta com hints, na mesma conexao
  hintedTable <- tbl(
    src = remote_con(lazyTable),
    from = hintedSql
  )

  # Retorna a tabela preguicosa com hints
  return(hintedTable)
}
####
## Fim
#
