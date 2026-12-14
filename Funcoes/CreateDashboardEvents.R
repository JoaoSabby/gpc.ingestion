#' @title Montar a aba de eventos de carga do painel
#'
#' @usage
#' CreateDashboardEvents(loadEvents, tableNames)
#'
#' @description
#' Monta a aba do painel com o histórico de cargas de cada tabela, classificando cada
#' evento como vigente, substituído por recarga ou sem manifesto.
#'
#' @details
#' Cada tabela tem um bloco próprio, com uma tabela interativa dos eventos e o detalhe
#' de cada evento.
#'
#' O painel é de acompanhamento e, por ora, não é chamado pela IngestCurrent.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(CreateDashboardEvents, code = FALSE), "CreateDashboardEvents")`
#'
#' @param loadEvents \code{tibble} dos eventos de carga de todo o histórico, lido por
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
#' eventsTab <- CreateDashboardEvents(loadEvents = loadEvents, tableNames = tableNames)
#' }
#'
#' @export
CreateDashboardEvents <- function(loadEvents, tableNames){

  ## Classifica cada evento: vigente, substituido por recarga ou sem manifesto
  loadEvents <- loadEvents |>
    mutate(
      EVENT_STATUS = fcase(
        is.na(ID_DI_LOAD_MANIFEST), "PENDING",
        IS_CURRENT == 1, "CURRENT",
        default = "REPLACED"
      )
    )

  ## Define rotulos e classes exibidos

  # Rotulo e classe de cada situacao
  statusLabels <- c(CURRENT = "Vigente", REPLACED = "Substituído", PENDING = "Sem manifesto")

  # Classe de cada situacao
  statusClasses <- c(CURRENT = "good", REPLACED = "neutral", PENDING = "warning")

  # Rotulo de cada motivo
  reasonLabels <- c(
    NEW_MONTH        = "Mês novo",
    HISTORY_LOAD     = "Carga histórica",
    SOURCE_CORRECTED = "Origem corrigida",
    LOAD_DEFECT      = "Defeito de carga",
    LAYOUT_CHANGED   = "Layout alterado",
    AUDIT_REQUEST    = "Pedido de auditoria"
  )

  ## Monta um bloco por tabela
  eventsTab <- CreateDashboardTablePanels(
    tableNames = tableNames,
    createTablePanel = function(tableName){

      # Eventos da tabela, do mais recente ao mais antigo
      tableEvents <- loadEvents |>
        filter(TABLE_NAME == tableName) |>
        arrange(desc(CREATED_AT)) |>
        mutate(MONTH = str_sub(DATA_REFERENCIA, 1L, 7L))

      # Eventos sem manifesto, a retomar
      pendingCount <- sum(tableEvents$EVENT_STATUS == "PENDING")

      # Cor do indicador de pendentes: alerta quando houver algum
      pendingStatus <- "good"

      # Com evento pendente, a cor vira alerta
      if(pendingCount > 0L){
        pendingStatus <- "warning"
      }

      # Indicadores da tabela
      tableKpis <- div(
        class = "gi-kpis",
        CreateDashboardKpi(
          kpiLabel  = "Eventos",
          kpiValue  = nrow(tableEvents),
          kpiStatus = "neutral"
        ),
        CreateDashboardKpi(
          kpiLabel  = "Meses vigentes",
          kpiValue  = sum(tableEvents$EVENT_STATUS == "CURRENT"),
          kpiStatus = "good"
        ),
        CreateDashboardKpi(
          kpiLabel  = "Recargas",
          kpiValue  = sum(!tableEvents$EVENT_REASON %in% c("NEW_MONTH", "HISTORY_LOAD")),
          kpiStatus = "neutral"
        ),
        CreateDashboardKpi(
          kpiLabel  = "Sem manifesto",
          kpiValue  = pendingCount,
          kpiNote   = "evento a retomar",
          kpiStatus = pendingStatus
        ),
        CreateDashboardKpi(
          kpiLabel  = "Último evento",
          kpiValue  = str_sub(tableEvents$CREATED_AT[[1L]], 1L, 10L),
          kpiNote   = tableEvents$MONTH[[1L]],
          kpiStatus = "neutral"
        )
      )

      # Eventos com o detalhe do arquivo e da justificativa
      eventTable <- reactable(
        data = tableEvents |>
          select(
            MONTH, CREATED_AT, EVENT_STATUS, EVENT_REASON, SOURCE_KIND, LOAD_MODE,
            FILE_ENCODING, TOTAL_ROW_COUNT, LOADED_ROW_COUNT, PARTITION_NAME
          ),
        columns = list(
          MONTH = colDef(name = "Mês", width = 85),
          CREATED_AT = colDef(name = "Criado em", width = 160),
          EVENT_STATUS = colDef(
            name = "Situação",
            width = 135,
            cell = function(statusValue){
              span(
                class = paste0("gi-pill is-", statusClasses[[statusValue]]),
                statusLabels[[statusValue]]
              )
            }
          ),
          EVENT_REASON = colDef(
            name = "Motivo",
            minWidth = 140,
            cell = function(reasonValue) reasonLabels[[reasonValue]]
          ),
          SOURCE_KIND = colDef(name = "Origem", width = 90),
          LOAD_MODE = colDef(name = "Modo", width = 85),
          FILE_ENCODING = colDef(name = "Encoding", width = 90),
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
          ),
          PARTITION_NAME = colDef(
            name = "Partição selada",
            minWidth = 140,
            cell = function(partitionName) fcoalesce(as.character(partitionName), "—")
          )
        ),
        details = function(rowIndex){

          # Evento da linha expandida
          eventRow <- tableEvents[rowIndex, ]

          # Campos do detalhe; ausente vira travessao
          detailFields <- c(
            "Evento"          = eventRow$ID_DI_LOAD_EVENT,
            "Execução"        = eventRow$TASK_RUN_ID,
            "Justificativa"   = eventRow$REASON_TEXT,
            "Solicitado por"  = eventRow$REQUESTED_BY,
            "Servidor"        = eventRow$HOST_NAME,
            "ZIP de origem"   = eventRow$SOURCE_ZIP,
            "Arquivo"         = eventRow$SOURCE_FILE,
            "SHA-256"         = eventRow$FILE_SHA256,
            "Tamanho (bytes)" = FormatDashboardNumber(eventRow$FILE_SIZE_BYTES),
            "Válidas"         = FormatDashboardNumber(eventRow$VALID_ROW_COUNT),
            "Rejeitadas"      = FormatDashboardNumber(eventRow$REJECTED_ROW_COUNT),
            "Manifesto em"    = eventRow$MANIFEST_CREATED_AT
          )
          detailFields[is.na(detailFields)] <- "—"

          # Monta a lista de definicoes do evento
          eventDetail <- div(
            class = "gi-detail",
            tags$dl(map2(
              .x = names(detailFields),
              .y = detailFields,
              .f = function(fieldName, fieldValue){
                div(tags$dt(fieldName), tags$dd(class = "gi-mono", fieldValue))
              }
            ))
          )

          # Retorna a lista de definicoes do evento
          return(eventDetail)
        },
        highlight = TRUE,
        compact = TRUE,
        defaultPageSize = 12
      )

      # Monta cabecalho, indicadores e eventos da tabela
      tablePanel <- tagList(
        div(
          class = "gi-page-head",
          h2(tableName),
          div(class = "gi-meta", "DI_LOAD_EVENT e DI_LOAD_MANIFEST, todo o histórico")
        ),
        tableKpis,
        card(
          card_header(
            "Eventos de carga",
            span(class = "gi-card-note", "clique na linha para ver arquivo, hash e justificativa")
          ),
          card_body(eventTable)
        )
      )

      # Retorna o painel da tabela
      return(tablePanel)
    }
  )

  # Retorna a aba de eventos
  return(eventsTab)
}
####
## Fim
#
