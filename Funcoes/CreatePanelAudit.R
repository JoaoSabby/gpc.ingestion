#' @title Montar a aba Audit do Painel Ingestion
#'
#' @usage
#' CreatePanelAudit(auditFindings, shownManifest, auditManifest, sourceDataLayout)
#'
#' @description
#' Monta a aba Audit do Painel Ingestion: indicadores de linhas lidas, rejeitadas e
#' apontamentos e uma tabela com um registro rejeitado por linha que, ao abrir, mostra o
#' registro bruto marcado e a constraint ou o teste de cada apontamento.
#'
#' @details
#' O indicador de linhas rejeitadas fica amarelo com qualquer rejeição e vermelho acima
#' de \code{max_rejected_pct}. Cada registro mostra as regras violadas em etiquetas
#' coloridas, as colunas apontadas ("Linha inteira" quando o apontamento é da linha) e o
#' registro bruto. O detalhe vem de \code{\link{CreatePanelAuditRecord}}.
#'
#' Quando o arquivo repete uma entrega anterior, os apontamentos são os da entrega
#' original (\code{auditManifest}).
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(CreatePanelAudit, code = FALSE), "CreatePanelAudit")`
#'
#' @param auditFindings \code{tibble} de \code{\link{ReadAuditFindings}}.
#' @param shownManifest \code{tibble} de uma linha com o manifesto exibido no painel.
#' @param auditManifest \code{tibble} de uma linha com o manifesto dono dos
#'   apontamentos: o original, quando houver, senão o exibido.
#' @param sourceDataLayout \code{tibble} do nó \code{sourceDataLayout}, com uma linha
#'   por campo do layout.
#'
#' @return Objeto \code{htmltools} com a aba Audit.
#'
#' @seealso \code{\link{ReadAuditFindings}}, \code{\link{CreatePanelManifest}}
#'
#' @references
#' Lin, G. reactable: Interactive Data Tables for R (expandable row details).
#' \url{https://glin.github.io/reactable/articles/examples.html#expandable-row-details}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' auditPage <- CreatePanelAudit(
#'   auditFindings = auditFindings,
#'   shownManifest = shownManifest,
#'   auditManifest = auditManifest,
#'   sourceDataLayout = sourceDataLayout
#' )
#' }
#'
#' @export
CreatePanelAudit <- function(auditFindings, shownManifest, auditManifest, sourceDataLayout){

  ## Calcula o percentual rejeitado e o status do indicador

  # Linhas lidas e rejeitadas da entrega dona dos apontamentos
  readRows <- auditManifest$TOTAL_ROW_COUNT
  rejectedRows <- auditManifest$REJECTED_ROW_COUNT

  # Percentual das linhas lidas que foram rejeitadas
  rejectedPct <- 100 * rejectedRows / max(readRows, 1, na.rm = TRUE)

  # Amarelo com qualquer rejeicao, vermelho acima do limite
  rejectedStatus <- "good"
  if(isTRUE(rejectedRows > 0)){
    rejectedStatus <- "warning"
  }
  if(isTRUE(rejectedPct > ConfigGet("max_rejected_pct"))){
    rejectedStatus <- "critical"
  }

  ## Monta os indicadores
  auditKpis <- div(
    class = "gi-kpis",
    CreateDashboardKpi(
      kpiLabel = "Linhas lidas",
      kpiValue = FormatDashboardNumber(readRows)
    ),
    CreateDashboardKpi(
      kpiLabel = "Linhas rejeitadas",
      kpiValue = FormatDashboardNumber(rejectedRows),
      kpiNote = paste0(
        FormatDashboardNumber(rejectedPct, 2L), "% das lidas · limite ",
        ConfigGet("max_rejected_pct"), "%"
      ),
      kpiStatus = rejectedStatus
    ),
    CreateDashboardKpi(
      kpiLabel = "Apontamentos",
      kpiValue = FormatDashboardNumber(nrow(auditFindings)),
      kpiNote = "linha × regra"
    )
  )

  ## Monta uma linha por registro rejeitado, com as regras e as colunas apontadas
  lineTable <- auditFindings |>
    group_by(LINE_NUMBER, RAW_RECORD) |>
    summarise(
      RULES = list(distinct(tibble(RULE_LABEL, RULE_COLOR))),
      COLUMNS = str_flatten(funique(fcoalesce(COLUMN_NAME, "Linha inteira")), collapse = ", "),
      .groups = "drop"
    ) |>
    arrange(LINE_NUMBER)

  ## Monta a tabela de registros; o clique abre o registro bruto marcado e a constraint
  lineGrid <- reactable(
    select(lineTable, LINE_NUMBER, RULES, COLUMNS, RAW_RECORD),
    searchable = TRUE,
    highlight = TRUE,
    defaultPageSize = 20L,
    onClick = "expand",
    rowStyle = list(cursor = "pointer"),
    language = reactableLang(
      searchPlaceholder = "Buscar",
      noData = "Sem registros",
      pageNext = "Próxima",
      pagePrevious = "Anterior",
      pageInfo = "{rowStart}–{rowEnd} de {rows} linhas",
      detailsExpandLabel = "Ver o registro"
    ),
    details = function(rowIndex){
      CreatePanelAuditRecord(
        lineFindings = filter(auditFindings, LINE_NUMBER == lineTable$LINE_NUMBER[[rowIndex]]),
        layoutNames = sourceDataLayout$COLUMN_NAME
      )
    },
    columns = list(
      LINE_NUMBER = colDef(name = "Linha", minWidth = 70L, align = "right"),
      RULES = colDef(
        name = "Regra",
        minWidth = 220L,
        sortable = FALSE,
        cell = function(ruleList){
          map2(
            .x = ruleList$RULE_LABEL,
            .y = ruleList$RULE_COLOR,
            .f = function(ruleLabel, ruleColor){
              span(class = "gi-rule-chip", style = paste0("background:", ruleColor), ruleLabel)
            }
          )
        }
      ),
      COLUMNS = colDef(
        name = "Coluna",
        minWidth = 180L,
        cell = function(columnNames) span(class = "gi-mono", columnNames)
      ),
      RAW_RECORD = colDef(
        name = "Registro bruto",
        minWidth = 320L,
        cell = function(rawRecord) span(class = "gi-mono", rawRecord)
      )
    )
  )

  ## Monta o bloco dos registros, ou o aviso de entrega sem rejeicao
  recordBlock <- card(
    card_header(
      "Registros rejeitados",
      span(class = "gi-card-note", "clique no registro para ver o bruto marcado e a constraint")
    ),
    card_body(lineGrid)
  )

  # Entrega sem rejeicao
  if(nrow(auditFindings) == 0L){
    recordBlock <- div(class = "gi-empty", "Nenhuma linha rejeitada nesta entrega.")
  }

  ## Monta a origem dos apontamentos exibida no cabecalho
  auditSource <- "apontamentos desta entrega"

  # Arquivo repetido: os apontamentos sao os da entrega original
  if(auditManifest$ID_DI_INGEST_MANIFEST != shownManifest$ID_DI_INGEST_MANIFEST){
    auditSource <- "apontamentos da entrega original"
  }

  ## Monta a aba com cabecalho, indicadores, registros e rodape
  auditPage <- div(
    class = "gi-page",
    div(
      class = "gi-page-head",
      h2(shownManifest$TABLE_NAME, " · ", shownManifest$MONTH),
      div(class = "gi-meta", "DI_INGEST_AUDIT · ", auditSource)
    ),
    auditKpis,
    recordBlock,
    div(
      class = "gi-footer",
      paste0(
        "Gerado em ", FormatDashboardTime(Sys.time()),
        " a partir de DI_INGEST_MANIFEST, DI_INGEST_AUDIT, do layout do arquivo e do ",
        "dicionário do Oracle"
      )
    )
  )

  # Retorna a aba Audit
  return(auditPage)
}
####
## Fim
#
