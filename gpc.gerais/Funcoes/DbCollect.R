#' @title Coletar uma consulta dbplyr com registro no log do pipeline
#'
#' @usage
#' DbCollect(lazyTable, logger = TRUE)
#'
#' @description
#' Executa a consulta preguiçosa do dbplyr com \code{collect()} e, com \code{logger =
#' TRUE}, registra o SQL gerado e a quantidade de linhas no log do pipeline.
#'
#' @details
#' O SQL é obtido por \code{sql_render()} e gravado por
#' \code{\link{LoggerPipelineQuery}}, que só grava dentro de um pipeline \code{targets}
#' em execução. Substitui o \code{collect()} nas funções do pipeline.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(DbCollect, code = FALSE), "DbCollect")`
#'
#' @param lazyTable Tabela preguiçosa do dbplyr (\code{tbl_lazy}), por exemplo
#'   \code{Db("TABELA")} com verbos do dplyr.
#' @param logger Lógico. \code{TRUE} (padrão) registra a consulta no log do pipeline.
#'
#' @return \code{tibble} com o resultado da consulta.
#'
#' @seealso \code{\link{DbPull}}, \code{\link{LoggerPipelineQuery}}
#'
#' @references
#' dbplyr: A dplyr back end for databases. \url{https://dbplyr.tidyverse.org/}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' lastManifest <- Db(
#'   "DI_INGEST_MANIFEST",
#'   exibirTabela = FALSE) |> filter(TABLE_CODE == "TSTV01") |> DbCollect(
#' )
#' }
#'
#' @export
DbCollect <- function(lazyTable, logger = TRUE){

  ## Le o resultado da consulta no banco
  queryResult <- collect(lazyTable)

  ## Registra a consulta no log do pipeline
  if(logger){
    LoggerPipelineQuery(
      SQL = as.character(sql_render(lazyTable)),
      ROWS = as.integer64(nrow(queryResult))
    )
  }

  # Retorna o resultado da consulta
  return(queryResult)
}
####
## Fim
#
