#' @title Montar a aba Ingestões do Painel Global
#'
#' @usage
#' CreatePanelAccess(ingestManifests)
#'
#' @description
#' Monta a aba Ingestões do Painel Global: uma árvore com uma linha por tabela que, ao
#' abrir, mostra os meses, cada um com a ligação para o seu Painel Ingestion.
#'
#' @details
#' Cada mês mostra a entrega vigente; sem ela, o último manifesto do mês, de modo que a
#' carga que parou no caminho também aparece. Arquivo repetido (manifesto com
#' \code{ID_DI_INGEST_MANIFEST_ORIGINAL}) aparece com a fase "Arquivo repetido".
#'
#' A ligação \code{<TABLE_NAME>/<AAAAMMDD>/index.html} é relativa à pasta
#' \code{path_report} e só aparece quando o Painel Ingestion existe nessa pasta. A
#' busca e os filtros funcionam no próprio HTML, sem servidor.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(CreatePanelAccess, code = FALSE), "CreatePanelAccess")`
#'
#' @param ingestManifests \code{tibble} de \code{\link{ReadIngestManifests}}.
#'
#' @return Objeto \code{htmltools} com a aba Ingestões.
#'
#' @seealso \code{\link{CreatePanelOverview}}, \code{\link{CreateIngestionPanel}}
#'
#' @references
#' Lin, G. reactable: Interactive Data Tables for R (grouping and aggregation).
#' \url{https://glin.github.io/reactable/articles/examples.html#grouping-and-aggregation}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' accessPage <- CreatePanelAccess(ReadIngestManifests())
#' }
#'
#' @export
CreatePanelAccess <- function(ingestManifests){

  ## Separa a entrega vigente, o ultimo manifesto e a quantidade de entregas de cada mes

  # Entrega vigente de cada tabela no mes
  currentManifests <- ingestManifests |>
    filter(IS_CURRENT == 1L) |>
    select(
      TABLE_NAME,
      DATA_REFERENCIA,
      TOTAL_ROW_COUNT,
      LOADED_ROW_COUNT,
      REJECTED_ROW_COUNT,
      CREATED_AT
    )

  # Ultimo manifesto de cada tabela no mes, em qualquer fase
  lastManifests <- ingestManifests |>
    arrange(desc(ID_DI_INGEST_MANIFEST)) |>
    distinct(TABLE_NAME, DATA_REFERENCIA, .keep_all = TRUE) |>
    select(
      TABLE_NAME,
      DATA_REFERENCIA,
      MONTH,
      LOAD_MODE,
      INGEST_PHASE,
      ID_DI_INGEST_MANIFEST_ORIGINAL,
      LAST_TOTAL = TOTAL_ROW_COUNT,
      LAST_REJECTED = REJECTED_ROW_COUNT
    )

  # Quantidade de entregas da tabela no mes
  deliveryCounts <- ingestManifests |>
    count(TABLE_NAME, DATA_REFERENCIA, name = "DELIVERY_COUNT")

  ## Monta uma linha por tabela x mes, com a ligacao para o Painel Ingestion quando existe
  accessTable <- lastManifests |>
    left_join(currentManifests, by = c("TABLE_NAME", "DATA_REFERENCIA")) |>
    left_join(deliveryCounts, by = c("TABLE_NAME", "DATA_REFERENCIA")) |>
    mutate(
      TOTAL_ROW_COUNT = fcoalesce(TOTAL_ROW_COUNT, LAST_TOTAL),
      REJECTED_ROW_COUNT = fcoalesce(REJECTED_ROW_COUNT, LAST_REJECTED),
      INGEST_PHASE = fifelse(is.na(ID_DI_INGEST_MANIFEST_ORIGINAL), INGEST_PHASE, "REPEATED"),
      REJECTED_PCT = 100 * REJECTED_ROW_COUNT / pmax(TOTAL_ROW_COUNT, 1),
      PANEL_LINK = file.path(TABLE_NAME, str_remove_all(DATA_REFERENCIA, "-"), "index.html"),
      PANEL_LINK = fifelse(
        file.exists(file.path(ConfigGet("path_report"), PANEL_LINK)),
        PANEL_LINK,
        NA_character_
      )
    ) |>
    arrange(TABLE_NAME, desc(MONTH)) |>
    select(
      TABLE_NAME,
      MONTH,
      LOAD_MODE,
      INGEST_PHASE,
      LOADED_ROW_COUNT,
      REJECTED_ROW_COUNT,
      REJECTED_PCT,
      DELIVERY_COUNT,
      CREATED_AT,
      PANEL_LINK
    )

  ## Define o rotulo e a cor da pilula de cada fase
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

  ## Define o percentual de rejeitadas que pinta a barra de vermelho
  maxRejectedPct <- ConfigGet("max_rejected_pct")

  # Maior percentual da coluna, base da largura das barras
  maxBarPct <- max(accessTable$REJECTED_PCT, maxRejectedPct, na.rm = TRUE)

  ## Monta a arvore tabela -> meses, com busca e filtros no proprio HTML
  accessGrid <- reactable(
    accessTable,
    groupBy = "TABLE_NAME",
    searchable = TRUE,
    filterable = TRUE,
    highlight = TRUE,
    defaultPageSize = 25L,
    theme = reactableTheme(headerStyle = list(fontWeight = 600)),
    language = reactableLang(
      searchPlaceholder = "Buscar",
      noData = "Sem registros",
      pageNext = "Próxima",
      pagePrevious = "Anterior",
      pageInfo = "{rowStart}–{rowEnd} de {rows} linhas",
      filterPlaceholder = "Filtrar",
      groupExpandLabel = "Ver meses"
    ),
    columns = list(
      TABLE_NAME = colDef(
        name = "Tabela",
        minWidth = 180L,
        html = TRUE,
        grouped = JS(paste0(
          "function (cell) { return '<b>' + cell.value + '</b> <span class=\"gi-meta\">' + ",
          "cell.subRows.length + ' meses</span>'; }"
        ))
      ),
      MONTH = colDef(name = "Mês", aggregate = "max", minWidth = 90L),
      LOAD_MODE = colDef(name = "Modo", aggregate = "unique", minWidth = 80L),
      INGEST_PHASE = colDef(
        name = "Fase",
        minWidth = 150L,
        cell = function(ingestPhase){
          span(class = paste("gi-pill", phaseClass[[ingestPhase]]), phaseLabels[[ingestPhase]])
        }
      ),
      LOADED_ROW_COUNT = colDef(
        name = "Linhas carregadas",
        aggregate = "sum",
        filterable = FALSE,
        format = colFormat(separators = TRUE, locales = "pt-BR")
      ),
      REJECTED_ROW_COUNT = colDef(
        name = "Rejeitadas",
        aggregate = "sum",
        filterable = FALSE,
        format = colFormat(separators = TRUE, locales = "pt-BR")
      ),
      REJECTED_PCT = colDef(
        name = "% rejeitadas",
        filterable = FALSE,
        minWidth = 130L,
        cell = function(rejectedPct){

          # Barra vermelha acima do limite de rejeicao
          barStatus <- NULL
          if(isTRUE(rejectedPct > maxRejectedPct)){
            barStatus <- "critical"
          }

          # Barra proporcional ao maior percentual, com o valor ao lado
          CreateDashboardBarCell(
            cellValue = rejectedPct,
            maxValue = maxBarPct,
            cellLabel = paste0(FormatDashboardNumber(rejectedPct, 2L), "%"),
            barStatus = barStatus
          )
        }
      ),
      DELIVERY_COUNT = colDef(
        name = "Entregas",
        aggregate = "sum",
        filterable = FALSE,
        minWidth = 80L
      ),
      CREATED_AT = colDef(name = "Registrada em (UTC)", aggregate = "max", minWidth = 150L),
      PANEL_LINK = colDef(
        name = "",
        filterable = FALSE,
        sortable = FALSE,
        minWidth = 110L,
        cell = function(panelLink){

          # Sem Painel Ingestion na pasta, a celula fica vazia
          if(is.na(panelLink)){
            return(NULL)
          }

          # Ligacao para o Painel Ingestion do mes
          tags$a(class = "gi-open-link", href = panelLink, "Abrir painel →")
        }
      )
    )
  )

  ## Monta a aba com cabecalho, arvore e rodape
  accessPage <- div(
    class = "gi-page",
    div(
      class = "gi-page-head",
      h2("Ingestões por tabela e mês"),
      div(class = "gi-meta", "Clique na tabela para ver os meses; cada mês abre o Painel Ingestion")
    ),
    card(card_body(accessGrid)),
    div(class = "gi-footer", "Busca e filtros valem para todas as colunas")
  )

  # Retorna a aba Ingestoes
  return(accessPage)
}
####
## Fim
#
