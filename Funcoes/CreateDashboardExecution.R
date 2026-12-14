#' @title Montar a aba de execução do painel
#'
#' @usage
#' CreateDashboardExecution(stepDurations, ingestRunId)
#'
#' @description
#' Monta a aba do painel com a duração dos passos do pipeline: indicadores da execução,
#' gráfico do tempo de cada passo frente à mediana do histórico e tabelas por passo e
#' por pipeline.
#'
#' @details
#' Sem store em disco não há duração, e a aba mostra um painel informativo. Os
#' pipelines da execução atual aparecem primeiro.
#'
#' O painel é de acompanhamento e é gerado pela \code{\link{IngestCurrent}} quando
#' \code{resultPanel = TRUE}.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(CreateDashboardExecution, code = FALSE), "CreateDashboardExecution")`
#'
#' @param stepDurations \code{tibble} devolvido por \code{\link{ReadStepDurations}}.
#' @param ingestRunId Texto escalar com o identificador da execução
#'   (\code{ID_DI_INGEST_RUN}).
#'
#' @return Objeto \code{htmltools} com o conteúdo da aba.
#'
#' @seealso \code{\link{ReadStepDurations}}, \code{\link{CreateIngestionDashboard}}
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
#' executionTab <- CreateDashboardExecution(
#'   stepDurations = stepDurations,
#'   ingestRunId = ingestRunId
#' )
#' }
#'
#' @export
CreateDashboardExecution <- function(stepDurations, ingestRunId){

  ## Sem store em disco nao ha duracao para mostrar
  if(nrow(stepDurations) == 0L){

    # Monta o cabecalho com a mensagem de store ausente
    emptyPanel <- tagList(
      div(class = "gi-page-head", h2("Execução dos passos")),
      card(card_body(div(class = "gi-empty", "Nenhum store do targets encontrado.")))
    )

    # Retorna o painel sem store
    return(emptyPanel)
  }

  ## Resume a duracao por passo e por entrega

  # Estatisticas de cada passo em todo o historico, na ordem do pipeline
  stepStats <- stepDurations |>
    group_by(STEP_NAME) |>
    summarise(
      STEP_ORDER = median(STEP_ORDER),
      RUN_COUNT = n(),
      MEDIAN_SECONDS = median(SECONDS),
      P90_SECONDS = quantile(SECONDS, probs = 0.9, names = FALSE),
      MAX_SECONDS = max(SECONDS),
      ERROR_COUNT = sum(HAS_ERROR),
      .groups = "drop"
    ) |>
    arrange(STEP_ORDER)

  # Tempo somado de cada passo nesta execucao
  runStepSeconds <- stepDurations |>
    filter(ID_DI_INGEST_RUN == ingestRunId) |>
    group_by(STEP_NAME) |>
    summarise(RUN_SECONDS = sum(SECONDS), .groups = "drop")

  # Duracao total de cada entrega, marcando as desta execucao
  manifestSeconds <- stepDurations |>
    group_by(ID_DI_INGEST_MANIFEST, ID_DI_INGEST_RUN, TABLE_NAME, DATA_REFERENCIA) |>
    summarise(SECONDS = sum(SECONDS), .groups = "drop") |>
    mutate(IS_RUN = ID_DI_INGEST_RUN == ingestRunId)

  # Entregas desta execucao
  runManifests <- manifestSeconds |>
    filter(IS_RUN)

  ## Calcula os indicadores da execucao

  # Pipeline mais longo desta execucao; sem entrega, valores ausentes
  longestSeconds <- NA_real_

  # Tabela do pipeline mais longo; sem entrega, nenhuma
  longestTable <- NULL

  # Com entrega, le a duracao e a tabela do mais longo
  if(nrow(runManifests) > 0L){
    longestSeconds <- max(runManifests$SECONDS)
    longestTable <- runManifests$TABLE_NAME[[which.max(runManifests$SECONDS)]]
  }

  # Passo mais lento desta execucao; sem entrega, valores ausentes
  slowestSeconds <- NA_real_

  # Nome do passo mais lento; sem entrega, travessao
  slowestStep <- "—"

  # Com passo medido, le a duracao e o nome do mais lento
  if(nrow(runStepSeconds) > 0L){
    slowestSeconds <- max(runStepSeconds$RUN_SECONDS)
    slowestStep <- runStepSeconds$STEP_NAME[[which.max(runStepSeconds$RUN_SECONDS)]]
  }

  # Indicadores
  executionKpis <- div(
    class = "gi-kpis",
    CreateDashboardKpi(
      kpiLabel = "Pipelines nesta execução",
      kpiValue = nrow(runManifests),
      kpiStatus = "neutral"
    ),
    CreateDashboardKpi(
      kpiLabel = "Tempo somado",
      kpiValue = paste(FormatDashboardNumber(sum(runManifests$SECONDS), 1L), "s"),
      kpiNote = "soma dos passos",
      kpiStatus = "neutral"
    ),
    CreateDashboardKpi(
      kpiLabel = "Pipeline mais longo",
      kpiValue = paste(
        FormatDashboardNumber(
          numberValue = longestSeconds,
          decimalDigits = 1L
        ),
        "s"
      ),
      kpiNote = longestTable,
      kpiStatus = "neutral"
    ),
    CreateDashboardKpi(
      kpiLabel = "Passo mais lento",
      kpiValue = paste(
        FormatDashboardNumber(
          numberValue = slowestSeconds,
          decimalDigits = 1L
        ),
        "s"
      ),
      kpiNote = slowestStep,
      kpiStatus = "warning"
    ),
    CreateDashboardKpi(
      kpiLabel = "Pipelines no histórico",
      kpiValue = nrow(manifestSeconds),
      kpiNote = "stores em disco",
      kpiStatus = "neutral"
    )
  )

  ## Monta o grafico do tempo de cada passo: nesta execucao e mediana do historico

  # Passos de baixo para cima, para o primeiro ficar no topo do grafico
  stepChartData <- stepStats |>
    left_join(y = runStepSeconds, by = "STEP_NAME") |>
    mutate(
      RUN_SECONDS = round(fcoalesce(RUN_SECONDS, 0), 2L),
      HISTORY_MEDIAN = round(MEDIAN_SECONDS, 2L)
    ) |>
    arrange(desc(STEP_ORDER))

  # Altura proporcional a quantidade de passos
  chartHeight <- paste0(max(300, 30 * nrow(stepStats) + 80), "px")

  # Barras horizontais por passo
  stepChart <- stepChartData |>
    e_charts(STEP_NAME, height = chartHeight, width = "100%") |>
    e_bar(
      RUN_SECONDS,
      name = "Nesta execução (soma das tabelas)",
      itemStyle = list(borderRadius = c(0, 4, 4, 0))
    ) |>
    e_bar(
      HISTORY_MEDIAN,
      name = "Mediana histórica por pipeline",
      itemStyle = list(borderRadius = c(0, 4, 4, 0))
    ) |>
    e_flip_coords() |>
    e_color(ConfigGet("report_palette")[c(1, 2)]) |>
    e_tooltip(trigger = "axis") |>
    e_legend(bottom = 0) |>
    e_grid(left = 8, right = 24, top = 8, bottom = 40, containLabel = TRUE)

  ## Monta a tabela das estatisticas de cada passo

  # Maior mediana, base das barras
  maxMedian <- max(stepStats$MEDIAN_SECONDS)

  # Celula de segundos com duas casas
  secondsCell <- function(seconds) FormatDashboardNumber(numberValue = seconds, decimalDigits = 2L)

  # Tabela dos passos
  stepTable <- reactable(
    data = stepStats |>
      select(STEP_NAME, RUN_COUNT, MEDIAN_SECONDS, P90_SECONDS, MAX_SECONDS, ERROR_COUNT),
    columns = list(
      STEP_NAME = colDef(
        name = "Passo",
        minWidth = 170,
        cell = function(stepName) span(class = "gi-mono", stepName)
      ),
      RUN_COUNT = colDef(name = "Execuções", width = 100, align = "right"),
      MEDIAN_SECONDS = colDef(
        name = "Mediana (s)",
        minWidth = 160,
        cell = function(seconds){
          CreateDashboardBarCell(
            cellValue = seconds,
            maxValue = maxMedian,
            cellLabel = FormatDashboardNumber(numberValue = seconds, decimalDigits = 2L)
          )
        }
      ),
      P90_SECONDS = colDef(name = "P90 (s)", align = "right", cell = secondsCell),
      MAX_SECONDS = colDef(name = "Máximo (s)", align = "right", cell = secondsCell),
      ERROR_COUNT = colDef(name = "Erros", width = 80, align = "right")
    ),
    highlight = TRUE,
    compact = TRUE,
    pagination = FALSE
  )

  ## Monta a tabela da duracao de cada pipeline, os desta execucao primeiro

  # Entregas com o mes e a marca desta execucao
  manifestRows <- manifestSeconds |>
    arrange(desc(IS_RUN), desc(SECONDS)) |>
    mutate(
      MONTH = str_sub(DATA_REFERENCIA, 1L, 7L),
      IN_RUN = fifelse(IS_RUN, "Sim", "")
    ) |>
    select(TABLE_NAME, MONTH, IN_RUN, SECONDS)

  # Maior duracao, base das barras
  maxSeconds <- max(manifestRows$SECONDS)

  # Tabela dos pipelines
  pipelineTable <- reactable(
    data = manifestRows,
    columns = list(
      TABLE_NAME = colDef(name = "Tabela", minWidth = 140),
      MONTH = colDef(name = "Mês", width = 85),
      IN_RUN = colDef(name = "Nesta execução", width = 130, align = "center"),
      SECONDS = colDef(
        name = "Duração (s)",
        minWidth = 180,
        cell = function(seconds){
          CreateDashboardBarCell(
            cellValue = seconds,
            maxValue = maxSeconds,
            cellLabel = FormatDashboardNumber(numberValue = seconds, decimalDigits = 1L)
          )
        }
      )
    ),
    highlight = TRUE,
    compact = TRUE,
    defaultPageSize = 10
  )

  ## Monta a aba
  executionTab <- tagList(
    div(
      class = "gi-page-head",
      h2("Execução dos passos"),
      div(class = "gi-meta", "Duração registrada no store do targets de cada tabela e mês")
    ),
    executionKpis,
    layout_columns(
      fill = FALSE,
      col_widths = c(6, 6),
      card(card_header("Tempo por passo"), card_body(stepChart)),
      card(card_header("Passos em todo o histórico"), card_body(stepTable))
    ),
    card(card_header("Duração de cada pipeline"), card_body(pipelineTable))
  )

  # Retorna a aba de execucao
  return(executionTab)
}
####
## Fim
#
