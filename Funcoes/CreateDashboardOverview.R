#' @title Montar a aba de visão geral do painel
#'
#' @usage
#' CreateDashboardOverview(ingestionResults, ingestRunId, ingestManifests)
#'
#' @description
#' Monta a aba inicial do painel com os indicadores da execução e do histórico, o
#' gráfico de linhas válidas e rejeitadas por tabela e a tabela de resultado de cada
#' tabela.
#'
#' @details
#' O painel é de acompanhamento e é gerado pela \code{\link{IngestCurrent}} quando
#' \code{resultPanel = TRUE}.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(CreateDashboardOverview, code = FALSE), "CreateDashboardOverview")`
#'
#' @param ingestionResults \code{tibble} com o resultado de cada tabela na execução.
#' @param ingestRunId Texto escalar com o identificador da execução
#'   (\code{ID_DI_INGEST_RUN}).
#' @param ingestManifests \code{tibble} das entregas de todo o histórico.
#'
#' @return Objeto \code{htmltools} com o conteúdo da aba.
#'
#' @seealso \code{\link{CreateIngestionDashboard}}, \code{\link{CreateDashboardKpi}}
#'
#' @references
#' Coene, J. echarts4r: Create Interactive Graphs with Echarts JavaScript.
#' \url{https://echarts4r.john-coene.com/}
#'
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
#' overviewTab <- CreateDashboardOverview(
#'   ingestionResults = ingestionResults,
#'   ingestRunId = ingestRunId,
#'   ingestManifests = ingestManifests
#' )
#' }
#'
#' @export
CreateDashboardOverview <- function(ingestionResults, ingestRunId, ingestManifests){

  ## Prepara o resultado da execucao

  # Nome da tabela de cada resultado, lido das entregas; sem entrega, o codigo da tabela
  tableNames <- ingestManifests |>
    select(TABLE_CODE, TABLE_NAME) |>
    distinct(TABLE_CODE, .keep_all = TRUE)

  # Resultado por tabela, com as falhas primeiro
  runResults <- ingestionResults |>
    left_join(y = tableNames, by = "TABLE_CODE") |>
    mutate(
      TABLE_NAME = fcoalesce(TABLE_NAME, TABLE_CODE),
      MONTH = str_sub(DATA_REFERENCIA, 1L, 7L),
      STATUS_ORDER = match(LOAD_STATUS, c("FAIL", "COMPLETE", "SKIPPED")),
      LOADED_ROW_COUNT = FormatDashboardNumber(LOADED_ROW_COUNT)
    ) |>
    arrange(STATUS_ORDER, TABLE_NAME) |>
    select(TABLE_NAME, MONTH, LOAD_STATUS, LOADED_ROW_COUNT, MESSAGE)

  # Entregas desta execucao com as linhas contadas
  runManifests <- ingestManifests |>
    filter(
      ID_DI_INGEST_RUN == ingestRunId,
      !is.na(TOTAL_ROW_COUNT)
    )

  # Rotulo e classe de cada situacao
  statusLabels <- c(COMPLETE = "Carregada", SKIPPED = "Pulada", FAIL = "Falhou")

  # Classe de cada situacao
  statusClasses <- c(COMPLETE = "good", SKIPPED = "neutral", FAIL = "critical")

  ## Calcula os indicadores da execucao

  # Quantidade de tabelas por situacao
  completeCount <- sum(runResults$LOAD_STATUS == "COMPLETE")

  # Quantidade de tabelas puladas
  skippedCount <- sum(runResults$LOAD_STATUS == "SKIPPED")

  # Quantidade de tabelas com falha
  failCount <- sum(runResults$LOAD_STATUS == "FAIL")

  # Linhas lidas
  totalRows <- sum(runManifests$TOTAL_ROW_COUNT)

  # Linhas rejeitadas
  rejectedRows <- sum(runManifests$REJECTED_ROW_COUNT)

  # Percentual rejeitado; sem linhas lidas fica ausente
  rejectedPct <- NA_real_

  # Com linhas lidas, calcula o percentual
  if(totalRows > 0){
    rejectedPct <- 100 * rejectedRows / totalRows
  }

  # Cor das falhas: critica quando houve alguma
  failStatus <- "good"

  # Com falha, a cor vira critica
  if(failCount > 0L){
    failStatus <- "critical"
  }

  # Cor das rejeitadas: alerta quando houve alguma
  rejectedStatus <- "good"

  # Com linha rejeitada, a cor vira alerta
  if(rejectedRows > 0){
    rejectedStatus <- "warning"
  }

  # Indicadores da execucao
  runKpis <- div(
    class = "gi-kpis",
    CreateDashboardKpi(
      kpiLabel = "Tabelas",
      kpiValue = nrow(runResults),
      kpiNote = "nesta execução"
    ),
    CreateDashboardKpi(
      kpiLabel = "Carregadas",
      kpiValue = completeCount,
      kpiStatus = "good"
    ),
    CreateDashboardKpi(
      kpiLabel = "Puladas",
      kpiValue = skippedCount,
      kpiNote = "mês já carregado",
      kpiStatus = "neutral"
    ),
    CreateDashboardKpi(
      kpiLabel = "Falhas",
      kpiValue = failCount,
      kpiStatus = failStatus
    ),
    CreateDashboardKpi(
      kpiLabel = "Linhas carregadas",
      kpiValue = FormatDashboardNumber(sum(runManifests$LOADED_ROW_COUNT, na.rm = TRUE))
    ),
    CreateDashboardKpi(
      kpiLabel = "Linhas rejeitadas",
      kpiValue = FormatDashboardNumber(rejectedRows),
      kpiNote = paste0(
        FormatDashboardNumber(
          numberValue = rejectedPct,
          decimalDigits = 2L
        ),
        "% das lidas"
      ),
      kpiStatus = rejectedStatus
    )
  )

  ## Calcula os indicadores do historico acumulado

  # Meses carregados: pares distintos de tabela e mes com entrega vigente
  loadedMonths <- ingestManifests |>
    filter(IS_CURRENT == 1) |>
    distinct(TABLE_NAME, DATA_REFERENCIA) |>
    nrow()

  # Recargas: entregas de execucao com motivo fora da rotina
  reloadCount <- sum(!ingestManifests$RUN_REASON %in% c("NEW_MONTH", "HISTORY_LOAD"))

  # Linhas da versao vigente de cada mes
  currentRows <- sum(ingestManifests$LOADED_ROW_COUNT[ingestManifests$IS_CURRENT == 1])

  # Indicadores do historico
  historyKpis <- div(
    class = "gi-kpis",
    CreateDashboardKpi(
      kpiLabel = "Tabelas no histórico",
      kpiValue = n_distinct(ingestManifests$TABLE_NAME),
      kpiStatus = "neutral"
    ),
    CreateDashboardKpi(
      kpiLabel = "Meses carregados",
      kpiValue = loadedMonths,
      kpiNote = "tabela × mês",
      kpiStatus = "neutral"
    ),
    CreateDashboardKpi(
      kpiLabel = "Entregas",
      kpiValue = nrow(ingestManifests),
      kpiStatus = "neutral"
    ),
    CreateDashboardKpi(
      kpiLabel = "Recargas justificadas",
      kpiValue = reloadCount,
      kpiStatus = "neutral"
    ),
    CreateDashboardKpi(
      kpiLabel = "Linhas carregadas",
      kpiValue = FormatDashboardNumber(currentRows),
      kpiNote = "versão vigente de cada mês",
      kpiStatus = "neutral"
    )
  )

  ## Monta o grafico de linhas validas e rejeitadas por tabela nesta execucao

  # Sem tabela carregada, mensagem no lugar do grafico
  volumeChart <- div(class = "gi-empty", "Nenhuma tabela carregada nesta execução.")

  # Barras empilhadas por tabela e mes
  if(nrow(runManifests) > 0L){
    volumeChart <- runManifests |>
      mutate(TABLE_LABEL = paste(TABLE_NAME, str_sub(DATA_REFERENCIA, 1L, 7L))) |>
      e_charts(TABLE_LABEL, height = "320px", width = "100%") |>
      e_bar(VALID_ROW_COUNT, name = "Válidas", stack = "linhas") |>
      e_bar(
        REJECTED_ROW_COUNT,
        name = "Rejeitadas",
        stack = "linhas",
        itemStyle = list(borderRadius = c(0, 4, 4, 0))
      ) |>
      e_flip_coords() |>
      e_color(ConfigGet("report_palette")[c(1, 8)]) |>
      e_tooltip(trigger = "axis") |>
      e_legend(bottom = 0) |>
      e_grid(left = 8, right = 24, top = 16, bottom = 40, containLabel = TRUE)
  }

  ## Monta a tabela com o resultado de cada tabela nesta execucao
  resultTable <- reactable(
    data = runResults,
    columns = list(
      TABLE_NAME = colDef(name = "Tabela", minWidth = 140),
      MONTH = colDef(name = "Mês", width = 90),
      LOAD_STATUS = colDef(
        name = "Status",
        width = 120,
        cell = function(statusValue){
          span(
            class = paste0("gi-pill is-", statusClasses[[statusValue]]),
            statusLabels[[statusValue]]
          )
        }
      ),
      LOADED_ROW_COUNT = colDef(
        name = "Linhas carregadas",
        width = 150,
        align = "right"
      ),
      MESSAGE = colDef(name = "Mensagem", minWidth = 220)
    ),
    highlight = TRUE,
    compact = TRUE,
    defaultPageSize = 15
  )

  ## Monta a aba

  # Linha de identificacao da execucao
  runMeta <- paste0(
    "Execução ", ingestRunId,
    " · ", str_flatten(unique(runResults$MONTH), collapse = ", "),
    " · gerado em ", FormatDashboardTime(Sys.time())
  )

  # Cabecalho, indicadores, grafico e tabela da execucao, e indicadores do historico
  overviewTab <- tagList(
    div(
      class = "gi-page-head",
      h2("Última execução"),
      div(class = "gi-meta", runMeta)
    ),
    runKpis,
    layout_columns(
      fill = FALSE,
      col_widths = c(5, 7),
      card(card_header("Linhas lidas por tabela"), card_body(volumeChart)),
      card(card_header("Resultado por tabela"), card_body(resultTable))
    ),
    div(class = "gi-page-head", h2("Histórico acumulado")),
    historyKpis
  )

  # Retorna a aba de visao geral
  return(overviewTab)
}
####
## Fim
#
