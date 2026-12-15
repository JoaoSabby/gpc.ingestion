#' @title Ler as entregas da ingestão para os painéis
#'
#' @usage
#' ReadIngestManifests()
#'
#' @description
#' Lê da \code{DI_INGEST_MANIFEST} todas as entregas do histórico, com tabela, modo de
#' carga, execução e a marca da entrega vigente, e acrescenta o mês de referência.
#'
#' @details
#' A leitura usa o template \code{oracle_select_DI_INGEST_MANIFEST_HISTORY.sql}, em que
#' \code{IS_CURRENT = 1} marca a última entrega \code{CONCLUDED} sem manifesto original
#' de cada tabela no mês e \code{CREATED_AT} vem do UUIDv7 do manifesto, em UTC.
#'
#' O mês (\code{MONTH}, no formato \code{AAAA-MM}) é o eixo dos gráficos do Painel
#' Global. As contagens de linhas viram número, porque servem só à exibição nos
#' gráficos e nas tabelas dos painéis.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(ReadIngestManifests, code = FALSE), "ReadIngestManifests")`
#'
#' @return \code{tibble} com uma linha por manifesto, nas colunas do template e mais
#'   \code{MONTH}.
#'
#' @seealso \code{\link{CreateGlobalPanel}}, \code{\link{CreateIngestionPanel}}
#'
#' @references
#' RFC 9562. Universally Unique IDentifiers (UUIDs), seção 5.7.
#' \url{https://www.rfc-editor.org/rfc/rfc9562}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' ingestManifests <- ReadIngestManifests()
#' }
#'
#' @export
ReadIngestManifests <- function(){

  ## Le as entregas de todo o historico, com a entrega vigente marcada em IS_CURRENT
  ingestManifests <- DuckdbOracleQueryTemplate(
    fileTemplate = "oracle_select_DI_INGEST_MANIFEST_HISTORY.sql",
    logger = FALSE
  ) |>
    as_tibble()

  ## Acrescenta o mes e converte as contagens em numero, so para exibicao nos paineis
  ingestManifests <- ingestManifests |>
    mutate(
      MONTH = str_sub(DATA_REFERENCIA, 1L, 7L),
      across(ends_with("_ROW_COUNT"), as.numeric)
    )

  # Retorna as entregas do historico
  return(ingestManifests)
}
####
## Fim
#
