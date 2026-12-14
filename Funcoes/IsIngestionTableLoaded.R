#' @title Verificar se a tabela já foi carregada no mês
#'
#' @usage
#' IsIngestionTableLoaded(ingestionTable)
#'
#' @description
#' Indica se a tabela já tem entrega concluída no mês, único critério para pular a
#' tabela.
#'
#' @details
#' Conta, na \code{BDQ.DI_INGEST_MANIFEST}, os manifestos da tabela no mês com
#' \code{INGEST_PHASE = "CONCLUDED"}. Entrega interrompida, em qualquer outra fase, não
#' conta.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(IsIngestionTableLoaded, code = FALSE), "IsIngestionTableLoaded")`
#'
#' @param ingestionTable \code{tibble} de uma linha com \code{TABLE_CODE} e
#'   \code{DATA_REFERENCIA}.
#'
#' @return Lógico escalar: \code{TRUE} quando há entrega concluída no mês.
#'
#' @seealso \code{\link{RunPipeline}}, \code{\link{PublishManifest}}
#'
#' @references
#' dbplyr: A dplyr back end for databases. \url{https://dbplyr.tidyverse.org/}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' IsIngestionTableLoaded(ingestionTable)
#' }
#'
#' @export
IsIngestionTableLoaded <- function(ingestionTable){

  ## Conta as entregas concluidas da tabela no mes; entrega interrompida nao conta
  manifestCount <- Db("DI_INGEST_MANIFEST", exibirTabela = FALSE) |>
    filter(
      TABLE_CODE == !!ingestionTable$TABLE_CODE,
      DATA_REFERENCIA == !!as_date(ingestionTable$DATA_REFERENCIA),
      INGEST_PHASE == "CONCLUDED"
    ) |>
    count() |>
    pull(n) |>
    as.numeric()

  # Tabela carregada: ao menos uma entrega concluida no mes
  isLoaded <- (manifestCount > 0L)

  # Retorna TRUE quando a tabela ja tem entrega concluida no mes
  return(isLoaded)
}
####
## Fim
#
