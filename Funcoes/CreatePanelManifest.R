#' @title Montar a aba Manifesto do Painel Ingestion
#'
#' @usage
#' CreatePanelManifest(shownManifest, originalManifest, monthManifests)
#'
#' @description
#' Monta a aba Manifesto do Painel Ingestion: o manifesto da entrega em campo-valor e,
#' quando o arquivo repete uma entrega anterior, o manifesto original logo abaixo.
#'
#' @details
#' O cabeçalho mostra a tabela, o mês e a fase em pílula colorida; arquivo repetido
#' aparece como "Arquivo repetido". A ligação "Painel Global" volta para
#' \code{painel_ingestao.html}, dois níveis acima na pasta \code{path_report}.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(CreatePanelManifest, code = FALSE), "CreatePanelManifest")`
#'
#' @param shownManifest \code{tibble} de uma linha com o manifesto exibido.
#' @param originalManifest \code{tibble} com o manifesto original (zero ou uma linha).
#' @param monthManifests \code{tibble} com todos os manifestos da tabela no mês.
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
#' manifestPage <- CreatePanelManifest(
#'   shownManifest = shownManifest,
#'   originalManifest = originalManifest,
#'   monthManifests = monthManifests
#' )
#' }
#'
#' @export
CreatePanelManifest <- function(shownManifest, originalManifest, monthManifests){

  ## Define a fase exibida na pilula; arquivo repetido tem pilula propria
  shownPhase <- shownManifest$INGEST_PHASE

  # Manifesto com original e arquivo repetido
  if(nrow(originalManifest) == 1L){
    shownPhase <- "REPEATED"
  }

  # Rotulo e cor de cada fase
  phaseLabels <- c(
    CONCLUDED = "Concluída",
    REPEATED = "Arquivo repetido",
    LOADED = "Carregada",
    VALIDATED = "Validada",
    EXTRACTED = "Extraída"
  )
  phaseClass <- c(
    CONCLUDED = "is-good",
    REPEATED = "is-neutral",
    LOADED = "is-neutral",
    VALIDATED = "is-warning",
    EXTRACTED = "is-critical"
  )

  ## Monta o bloco do manifesto original, quando houver
  originalBlock <- NULL

  # Arquivo repetido: manifesto da entrega anterior com o mesmo arquivo
  if(nrow(originalManifest) == 1L){
    originalBlock <- card(
      card_header(
        "Manifesto original",
        span(class = "gi-card-note", "o arquivo é igual ao desta entrega anterior")
      ),
      card_body(CreatePanelManifestTable(originalManifest))
    )
  }

  ## Monta a aba com cabecalho, manifesto e o original abaixo
  manifestPage <- div(
    class = "gi-page",
    div(
      class = "gi-page-head",
      h2(
        shownManifest$TABLE_NAME, " · ", shownManifest$MONTH, " ",
        span(class = paste("gi-pill", phaseClass[[shownPhase]]), phaseLabels[[shownPhase]])
      ),
      tags$a(href = "../../painel_ingestao.html", "← Painel Global")
    ),
    card(
      card_header(
        "DI_INGEST_MANIFEST",
        span(class = "gi-card-note", paste(nrow(monthManifests), "manifesto(s) no mês"))
      ),
      card_body(CreatePanelManifestTable(shownManifest))
    ),
    originalBlock
  )

  # Retorna a aba Manifesto
  return(manifestPage)
}
####
## Fim
#
