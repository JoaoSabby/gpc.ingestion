CreateDashboardEvents <- function(loadEvents, tableNames){

  ## Situacao de cada evento: concluido, substituido por recarga ou sem manifesto
  loadEvents$EVENT_STATUS <- ifelse(
    is.na(loadEvents$ID_DI_LOAD_MANIFEST), "PENDING",
    ifelse(loadEvents$IS_CURRENT == 1, "CURRENT", "REPLACED")
  )
  statusLabels <- c(CURRENT = "Vigente", REPLACED = "Substituído", PENDING = "Sem manifesto")
  statusClasses <- c(CURRENT = "good", REPLACED = "neutral", PENDING = "warning")
  reasonLabels <- c(
    NEW_MONTH = "Mês novo", HISTORY_LOAD = "Carga histórica",
    SOURCE_CORRECTED = "Origem corrigida",
    LOAD_DEFECT = "Defeito de carga", LAYOUT_CHANGED = "Layout alterado",
    AUDIT_REQUEST = "Pedido de auditoria"
  )

  CreateDashboardTablePanels(tableNames, function(tableName){
    tableEvents <- loadEvents[loadEvents$TABLE_NAME == tableName, , drop = FALSE]
    tableEvents <- tableEvents[order(tableEvents$CREATED_AT, decreasing = TRUE), , drop = FALSE]
    tableEvents$MONTH <- substr(tableEvents$DATA_REFERENCIA, 1, 7)

    ## Indicadores da tabela
    tableKpis <- div(
      class = "gi-kpis",
      CreateDashboardKpi("Eventos", nrow(tableEvents), kpiStatus = "neutral"),
      CreateDashboardKpi("Meses vigentes", sum(tableEvents$EVENT_STATUS == "CURRENT"),
        kpiStatus = "good"),
      CreateDashboardKpi("Recargas", sum(!tableEvents$EVENT_REASON %in% c("NEW_MONTH",
        "HISTORY_LOAD")), kpiStatus = "neutral"),
      CreateDashboardKpi("Sem manifesto", sum(tableEvents$EVENT_STATUS == "PENDING"),
        "evento a retomar",
        if(any(tableEvents$EVENT_STATUS == "PENDING")) "warning" else "good"),
      CreateDashboardKpi("Último evento", substr(tableEvents$CREATED_AT[1], 1, 10),
        tableEvents$MONTH[1], "neutral")
    )

    ## Eventos com o detalhe do arquivo e da justificativa
    eventTable <- reactable(
      tableEvents[c(
        "MONTH", "CREATED_AT", "EVENT_STATUS", "EVENT_REASON", "SOURCE_KIND", "LOAD_MODE",
        "FILE_ENCODING", "TOTAL_ROW_COUNT", "LOADED_ROW_COUNT", "PARTITION_NAME"
      )],
      columns = list(
        MONTH = colDef(name = "Mês", width = 85),
        CREATED_AT = colDef(name = "Criado em", width = 160),
        EVENT_STATUS = colDef(name = "Situação", width = 135, cell = function(statusValue){
          span(class = paste0("gi-pill is-", statusClasses[[statusValue]]),
            statusLabels[[statusValue]])
        }),
        EVENT_REASON = colDef(name = "Motivo", minWidth = 140,
          cell = function(reasonValue) reasonLabels[[reasonValue]]),
        SOURCE_KIND = colDef(name = "Origem", width = 90),
        LOAD_MODE = colDef(name = "Modo", width = 85),
        FILE_ENCODING = colDef(name = "Encoding", width = 90),
        TOTAL_ROW_COUNT = colDef(name = "Lidas", align = "right", width = 100,
          cell = function(rowCount) FormatDashboardNumber(rowCount)),
        LOADED_ROW_COUNT = colDef(name = "Carregadas", align = "right", width = 110,
          cell = function(rowCount) FormatDashboardNumber(rowCount)),
        PARTITION_NAME = colDef(name = "Partição selada", minWidth = 140,
          cell = function(partitionName) if(is.na(partitionName)) "—" else partitionName)
      ),
      details = function(rowIndex){
        eventRow <- tableEvents[rowIndex, , drop = FALSE]
        detailFields <- c(
          "Evento" = eventRow$ID_DI_LOAD_EVENT,
          "Execução" = eventRow$TASK_RUN_ID,
          "Justificativa" = eventRow$REASON_TEXT,
          "Solicitado por" = eventRow$REQUESTED_BY,
          "Servidor" = eventRow$HOST_NAME,
          "ZIP de origem" = eventRow$SOURCE_ZIP,
          "Arquivo" = eventRow$SOURCE_FILE,
          "SHA-256" = eventRow$FILE_SHA256,
          "Tamanho (bytes)" = FormatDashboardNumber(eventRow$FILE_SIZE_BYTES),
          "Válidas" = FormatDashboardNumber(eventRow$VALID_ROW_COUNT),
          "Rejeitadas" = FormatDashboardNumber(eventRow$REJECTED_ROW_COUNT),
          "Manifesto em" = eventRow$MANIFEST_CREATED_AT
        )
        detailFields[is.na(detailFields)] <- "—"
        div(class = "gi-detail", tags$dl(lapply(names(detailFields), function(fieldName){
          tagList(tags$dt(fieldName), tags$dd(class = "gi-mono", detailFields[[fieldName]]))
        })))
      },
      highlight = TRUE,
      compact = TRUE,
      defaultPageSize = 12
    )

    tagList(
      div(class = "gi-page-head", h2(tableName),
        div(class = "gi-meta", "DI_LOAD_EVENT e DI_LOAD_MANIFEST, todo o histórico")),
      tableKpis,
      card(card_header("Eventos de carga", span(class = "gi-card-note",
        "clique na linha para ver arquivo, hash e justificativa")), card_body(eventTable))
    )
  })
}
####
## Fim
#
