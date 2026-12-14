#' @title Ler a duração dos passos de cada pipeline
#'
#' @usage
#' ReadStepDurations(ingestManifests)
#'
#' @description
#' Localiza o store da última entrega de cada tabela e mês e lê, nos metadados do
#' \code{targets}, a duração de cada passo na ordem em que terminou.
#'
#' @details
#' O store de cada tabela e mês segue o caminho montado pelas tasks,
#' \code{<path_store>/<TABLE_CODE>/<AAAAMMDD>}, e guarda só a última entrega, achada
#' pela ordem do UUIDv7 do manifesto. Stores que
#' não estão mais em disco são ignorados; sem nenhum store, a função devolve a
#' estrutura vazia. A leitura usa \code{tar_meta()}. A função pertence ao painel, gerado
#' pela \code{\link{IngestCurrent}} quando \code{resultPanel = TRUE}.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(ReadStepDurations, code = FALSE), "ReadStepDurations")`
#'
#' @param ingestManifests \code{tibble} das entregas, elemento \code{ingestManifests}
#'   de \code{\link{ReadIngestionHistory}}.
#'
#' @return \code{tibble} com uma linha por passo: \code{ID_DI_INGEST_MANIFEST},
#'   \code{ID_DI_INGEST_RUN}, \code{TABLE_NAME}, \code{DATA_REFERENCIA},
#'   \code{STEP_ORDER}, \code{STEP_NAME}, \code{SECONDS} e \code{HAS_ERROR}.
#'
#' @seealso \code{\link{ReadIngestionHistory}}, \code{\link{CreateDashboardExecution}}
#'
#' @references
#' Landau, W. M. (2021). The targets R package. Journal of Open Source Software, 6(57),
#' 2959. \url{https://doi.org/10.21105/joss.02959}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' stepDurations <- ReadStepDurations(ingestionHistory$ingestManifests)
#' }
#'
#' @export
ReadStepDurations <- function(ingestManifests){

  ## Localiza o store de cada tabela e mes

  # O store guarda so a ultima entrega da tabela no mes; o UUIDv7 do manifesto segue o tempo
  lastManifests <- ingestManifests |>
    group_by(TABLE_CODE, DATA_REFERENCIA) |>
    slice_max(order_by = ID_DI_INGEST_MANIFEST, n = 1L, with_ties = FALSE) |>
    ungroup()

  # Store da tabela e mes, no mesmo caminho montado pelas tasks
  lastManifests <- lastManifests |>
    mutate(
      STORE_PIPELINE = file.path(
        ConfigGet("path_store"),
        TABLE_CODE,
        str_remove_all(DATA_REFERENCIA, "-")
      )
    )

  # Somente os stores ainda em disco
  lastManifests <- lastManifests |>
    filter(file.exists(file.path(STORE_PIPELINE, "meta", "meta")))

  ## Le a duracao de cada passo, na ordem em que terminou
  stepDurations <- map(
    .x = split(lastManifests, seq_row(lastManifests)),
    .f = function(lastManifest){

      # Metadados dos passos concluidos do store
      stepMeta <- tar_meta(
        fields = c("name", "type", "seconds", "time", "error"),
        store = lastManifest$STORE_PIPELINE
      ) |>
        filter(type == "stem", !is.na(time), !is.na(seconds)) |>
        arrange(time)

      # Uma linha por passo, com os dados da entrega
      manifestSteps <- tibble(
        ID_DI_INGEST_MANIFEST = lastManifest$ID_DI_INGEST_MANIFEST,
        ID_DI_INGEST_RUN = lastManifest$ID_DI_INGEST_RUN,
        TABLE_NAME = lastManifest$TABLE_NAME,
        DATA_REFERENCIA = lastManifest$DATA_REFERENCIA,
        STEP_ORDER = seq_row(stepMeta),
        STEP_NAME = stepMeta$name,
        SECONDS = as.numeric(stepMeta$seconds),
        HAS_ERROR = !is.na(stepMeta$error),
        .rows = nrow(stepMeta)
      )

      # Retorna os passos da entrega
      return(manifestSteps)
    }
  )

  ## Empilha os passos; sem store em disco, devolve a estrutura vazia
  stepDurations <- bind_rows(
    tibble(
      ID_DI_INGEST_MANIFEST = character(0),
      ID_DI_INGEST_RUN = character(0),
      TABLE_NAME = character(0),
      DATA_REFERENCIA = character(0),
      STEP_ORDER = integer(0),
      STEP_NAME = character(0),
      SECONDS = numeric(0),
      HAS_ERROR = logical(0)
    ),
    !!!stepDurations
  )

  # Retorna a duracao dos passos de todos os stores em disco
  return(stepDurations)
}
####
## Fim
#
