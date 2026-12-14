#' @title Montar a aba de entregas do painel
#'
#' @usage
#' CreateDashboardDeliveries(ingestManifests, tableNames)
#'
#' @description
#' Monta a aba do painel com o histórico de entregas de cada tabela, classificando cada
#' entrega como vigente, arquivo repetido, substituída ou não concluída.
#'
#' @details
#' Cada tabela tem um bloco próprio, com uma tabela interativa das entregas e o detalhe
#' de cada entrega. A ordem das entregas segue o UUIDv7 do manifesto.
#'
#' O painel é de acompanhamento e é gerado pela \code{\link{IngestCurrent}} quando
#' \code{resultPanel = TRUE}.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(CreateDashboardDeliveries, code = FALSE), "CreateDashboardDeliveries")`
#'
#' @param ingestManifests \code{tibble} das entregas de todo o histórico, lido por
#'   \code{\link{ReadIngestionHistory}}.
#' @param tableNames Vetor de caracteres com os nomes das tabelas, na ordem do seletor.
#'
#' @return Objeto \code{htmltools} com o conteúdo da aba.
#'
#' @seealso \code{\link{CreateIngestionDashboard}}, \code{\link{ReadIngestionHistory}}
#'
#' @references
#' Posit. bslib: Custom Bootstrap Sass themes for shiny and rmarkdown.
#' \url{https://rstudio.github.io/bslib/}
#'
#' Lin, G. reactable: Interactive Data Tables for R.
#' \url{https://glin.github.io/reactable/}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' deliveriesTab <- CreateDashboardDeliveries(
#'   ingestManifests = ingestManifests,
#'   tableNames = tableNames
#' )
#' }
#'
#' @export
CreateDashboardDeliveries <- function(ingestManifests, tableNames){

  ## Classifica cada entrega: vigente, arquivo repetido, substituida ou nao concluida
  ingestManifests <- ingestManifests |>
    mutate(
      DELIVERY_STATUS = fcase(
        INGEST_PHASE != "CONCLUDED", "PENDING",
        !is.na(ID_DI_INGEST_MANIFEST_ORIGINAL), "SAME_FILE",
        IS_CURRENT == 1, "CURRENT",
        default = "REPLACED"
      )
    )

  ## Define rotulos e classes exibidos

  # Rotulo e classe de cada situacao
  statusLabels <- c(
    CURRENT = "Vigente",
    SAME_FILE = "Arquivo repetido",
    REPLACED = "Substituída",
    PENDING = "Não concluída"
  )

  # Classe de cada situacao
  statusClasses <- c(
    CURRENT = "good",
    SAME_FILE = "neutral",
    REPLACED = "neutral",
    PENDING = "warning"
  )

  # Rotulo de cada motivo
  reasonLabels <- c(
    NEW_MONTH = "Mês novo",
    HISTORY_LOAD = "Carga histórica",
    SOURCE_CORRECTED = "Origem corrigida",
    LOAD_DEFECT = "Defeito de carga",
    LAYOUT_CHANGED = "Layout alterado",
    AUDIT_REQUEST = "Pedido de auditoria"
  )

  ## Monta um bloco por tabela
  deliveriesTab <- CreateDashboardTablePanels(
    tableNames = tableNames,
    createTablePanel = function(tableName){

      # Entregas da tabela, da mais recente a mais antiga
      tableManifests <- ingestManifests |>
        filter(TABLE_NAME == tableName) |>
        arrange(desc(ID_DI_INGEST_MANIFEST)) |>
        mutate(MONTH = str_sub(DATA_REFERENCIA, 1L, 7L))

      # Entregas nao concluidas
      pendingCount <- sum(tableManifests$DELIVERY_STATUS == "PENDING")

      # Cor do indicador de pendentes: alerta quando houver algum
      pendingStatus <- "good"

      # Com entrega nao concluida, a cor vira alerta
      if(pendingCount > 0L){
        pendingStatus <- "warning"
      }

      # Indicadores da tabela
      tableKpis <- div(
        class = "gi-kpis",
        CreateDashboardKpi(
          kpiLabel = "Entregas",
          kpiValue = nrow(tableManifests),
          kpiStatus = "neutral"
        ),
        CreateDashboardKpi(
          kpiLabel = "Meses vigentes",
          kpiValue = sum(tableManifests$DELIVERY_STATUS == "CURRENT"),
          kpiStatus = "good"
        ),
        CreateDashboardKpi(
          kpiLabel = "Recargas",
          kpiValue = sum(!tableManifests$RUN_REASON %in% c("NEW_MONTH", "HISTORY_LOAD")),
          kpiStatus = "neutral"
        ),
        CreateDashboardKpi(
          kpiLabel = "Não concluídas",
          kpiValue = pendingCount,
          kpiNote = "falha antes da conclusão",
          kpiStatus = pendingStatus
        ),
        CreateDashboardKpi(
          kpiLabel = "Última entrega",
          kpiValue = str_sub(tableManifests$CREATED_AT[[1L]], 1L, 10L),
          kpiNote = tableManifests$MONTH[[1L]],
          kpiStatus = "neutral"
        )
      )

      # Entregas com o detalhe do arquivo e da justificativa
      deliveryTable <- reactable(
        data = tableManifests |>
          select(
            MONTH, CREATED_AT, DELIVERY_STATUS, RUN_REASON, SOURCE_KIND, LOAD_MODE,
            INGEST_PHASE, TOTAL_ROW_COUNT, LOADED_ROW_COUNT
          ),
        columns = list(
          MONTH = colDef(name = "Mês", width = 85),
          CREATED_AT = colDef(name = "Criada em (UTC)", width = 160),
          DELIVERY_STATUS = colDef(
            name = "Situação",
            width = 135,
            cell = function(statusValue){
              span(
                class = paste0("gi-pill is-", statusClasses[[statusValue]]),
                statusLabels[[statusValue]]
              )
            }
          ),
          RUN_REASON = colDef(
            name = "Motivo",
            minWidth = 140,
            cell = function(reasonValue) reasonLabels[[reasonValue]]
          ),
          SOURCE_KIND = colDef(name = "Origem", width = 90),
          LOAD_MODE = colDef(name = "Modo", width = 85),
          INGEST_PHASE = colDef(name = "Fase", width = 105),
          TOTAL_ROW_COUNT = colDef(
            name = "Lidas",
            align = "right",
            width = 100,
            cell = function(rowCount) FormatDashboardNumber(rowCount)
          ),
          LOADED_ROW_COUNT = colDef(
            name = "Carregadas",
            align = "right",
            width = 110,
            cell = function(rowCount) FormatDashboardNumber(rowCount)
          )
        ),
        details = function(rowIndex){

          # Entrega da linha expandida
          manifestRow <- tableManifests[rowIndex, ]

          # Campos do detalhe; ausente vira travessao
          detailFields <- c(
            "Manifesto" = manifestRow$ID_DI_INGEST_MANIFEST,
            "Execução" = manifestRow$ID_DI_INGEST_RUN,
            "Justificativa" = manifestRow$REASON_TEXT,
            "Entrega de origem" = manifestRow$ID_DI_INGEST_MANIFEST_ORIGINAL,
            "ZIP de origem" = manifestRow$SOURCE_ZIP,
            "Arquivo" = manifestRow$SOURCE_FILE,
            "SHA-256" = manifestRow$FILE_SHA256,
            "Tamanho (bytes)" = FormatDashboardNumber(manifestRow$FILE_SIZE_BYTES),
            "Válidas" = FormatDashboardNumber(manifestRow$VALID_ROW_COUNT),
            "Rejeitadas" = FormatDashboardNumber(manifestRow$REJECTED_ROW_COUNT)
          )
          detailFields[is.na(detailFields)] <- "—"

          # Monta a lista de definicoes da entrega
          manifestDetail <- div(
            class = "gi-detail",
            tags$dl(map2(
              .x = names(detailFields),
              .y = detailFields,
              .f = function(fieldName, fieldValue){
                div(tags$dt(fieldName), tags$dd(class = "gi-mono", fieldValue))
              }
            ))
          )

          # Retorna a lista de definicoes da entrega
          return(manifestDetail)
        },
        highlight = TRUE,
        compact = TRUE,
        defaultPageSize = 12
      )

      # Monta cabecalho, indicadores e entregas da tabela
      tablePanel <- tagList(
        div(
          class = "gi-page-head",
          h2(tableName),
          div(class = "gi-meta", "DI_INGEST_RUN e DI_INGEST_MANIFEST, todo o histórico")
        ),
        tableKpis,
        card(
          card_header(
            "Entregas",
            span(class = "gi-card-note", "clique na linha para ver arquivo, hash e justificativa")
          ),
          card_body(deliveryTable)
        )
      )

      # Retorna o painel da tabela
      return(tablePanel)
    }
  )

  # Retorna a aba de entregas
  return(deliveriesTab)
}
####
## Fim
#
