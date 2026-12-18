#' @title Montar a aba Manifesto do Ingestion Report
#'
#' @usage
#' CreatePanelManifest(shownManifest)
#'
#' @description
#' Monta a aba Manifesto do Ingestion Report: o manifesto da tabela no mês em
#' campo-valor.
#'
#' @details
#' O cabeçalho mostra a tabela, o mês e a fase em pílula colorida. O manifesto é único
#' por tabela e mês e guarda a última execução que o atualizou.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(CreatePanelManifest, code = FALSE), "CreatePanelManifest")`
#'
#' @param shownManifest \code{tibble} de uma linha com o manifesto exibido.
#'
#' @return Objeto \code{htmltools} com a aba Manifesto.
#'
#' @seealso \code{\link{CreatePanelManifestTable}}, \code{\link{CreatePanelAudit}}
#'
#' @references
#' DAMA International (2017). DAMA-DMBOK: Data Management Body of Knowledge, 2a ed.,
#' cap. 12 (Metadata Management).
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' manifestPage <- CreatePanelManifest(shownManifest = shownManifest)
#' }
#'
#' @export
CreatePanelManifest <- function(shownManifest){

  ## Define a fase exibida na pilula
  shownPhase <- shownManifest$INGEST_PHASE

  # Rotulo e cor de cada fase
  phaseLabels <- c(
    CONCLUDED = "Concluída",
    REGISTERED = "Registrada",
    LOADED = "Carregada",
    VALIDATED = "Validada",
    EXTRACTED = "Extraída",
    STARTED = "Iniciada"
  )
  phaseClass <- c(
    CONCLUDED = "is-good",
    REGISTERED = "is-good",
    LOADED = "is-neutral",
    VALIDATED = "is-warning",
    EXTRACTED = "is-critical",
    STARTED = "is-critical"
  )

  ## Monta a aba com cabecalho e manifesto
  manifestPage <- div(
    class = "gi-page",
    div(
      class = "gi-page-head",
      h2(
        shownManifest$TABLE_NAME, " · ", shownManifest$MONTH, " ",
        span(class = paste("gi-pill", phaseClass[[shownPhase]]), phaseLabels[[shownPhase]])
      )
    ),
    card(
      card_header("DI_INGEST_MANIFEST"),
      card_body(CreatePanelManifestTable(shownManifest))
    )
  )

  # Retorna a aba Manifesto
  return(manifestPage)
}
####
## Fim
#
