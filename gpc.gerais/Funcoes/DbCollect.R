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
#' O erro do banco na leitura é capturado por \code{try_fetch()} e relançado por
#' \code{cli_abort()} com o SQL gerado pelo dbplyr (cortado em 1000 caracteres), tendo o
#' erro original como causa (\code{parent}).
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

  ## Monta a consulta antes da leitura

  # Avalia a tabela preguicosa fora do tratamento de erro: a falha ao montar a consulta
  # volta com a causa original, e o tratamento abaixo pode reler a tabela sem reavaliar
  # uma promessa que falhou
  force(lazyTable)

  ## Le o resultado da consulta no banco; o erro do banco volta com o SQL gerado
  queryResult <- try_fetch(
    expr = collect(lazyTable),
    error = function(dbError){

      # SQL gerado pelo dbplyr, cortado em 1000 caracteres para a mensagem
      sqlExcerpt <- str_trunc(
        string = as.character(sql_render(lazyTable)),
        width = 1000L,
        ellipsis = " [cortado]"
      )

      # Interrompe com o SQL, tendo o erro do banco como causa
      cli_abort(
        "Falha ao ler a consulta no banco. SQL: {sqlExcerpt}",
        parent = dbError
      )
    }
  )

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
