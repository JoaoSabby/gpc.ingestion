#' @title Ler uma coluna de uma consulta dbplyr com registro no log do pipeline
#'
#' @usage
#' DbPull(lazyTable, columnName, logger = TRUE)
#'
#' @description
#' Seleciona no banco só a coluna pedida, coleta a consulta por \code{\link{DbCollect}}
#' (com registro no log do pipeline) e devolve os valores da coluna como vetor.
#'
#' @details
#' A seleção é feita antes da coleta, de modo que só a coluna pedida trafega do banco.
#' Substitui o \code{pull()} nas funções do pipeline.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(DbPull, code = FALSE), "DbPull")`
#'
#' @param lazyTable Tabela preguiçosa do dbplyr (\code{tbl_lazy}).
#' @param columnName Texto com o nome da coluna.
#' @param logger Lógico. \code{TRUE} (padrão) registra a consulta no log do pipeline.
#'
#' @return Vetor com os valores da coluna, no tipo devolvido pelo banco.
#'
#' @seealso \code{\link{DbCollect}}, \code{\link{LoggerPipelineQuery}}
#'
#' @references
#' dbplyr: A dplyr back end for databases. \url{https://dbplyr.tidyverse.org/}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' ingestPhase <- Db("DI_INGEST_MANIFEST", exibirTabela = FALSE) |> DbPull("INGEST_PHASE")
#' }
#'
#' @export
DbPull <- function(lazyTable, columnName, logger = TRUE){

  ## Le do banco somente a coluna pedida
  columnTable <- lazyTable |>
    select(all_of(columnName)) |>
    DbCollect(logger = logger)

  ## Extrai os valores da coluna
  columnValues <- columnTable[[columnName]]

  # Retorna os valores da coluna
  return(columnValues)
}
####
## Fim
#
