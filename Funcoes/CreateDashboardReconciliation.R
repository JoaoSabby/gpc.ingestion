#' @title Montar a aba de reconciliação do painel
#'
#' @usage
#' CreateDashboardReconciliation(loadEvents, tableNames)
#'
#' @description
#' Monta a aba do painel com as checagens de reconciliação das contagens de cada evento
#' de carga.
#'
#' @details
#' As checagens R1 e R4 interrompem o pipeline, então valem sempre que há manifesto; as
#' demais são calculadas sobre as contagens gravadas. Tabela sem mês vigente mostra um
#' painel informativo.
#'
#' O painel é de acompanhamento e, por ora, não é chamado pela IngestCurrent.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(CreateDashboardReconciliation, code = FALSE), "CreateDashboardReconciliation")`
#'
#' @param loadEvents \code{tibble} dos eventos de carga de todo o histórico.
#' @param tableNames Vetor de caracteres com os nomes das tabelas, na ordem do seletor.
#'
#' @return Objeto \code{htmltools} com o conteúdo da aba.
#'
#' @seealso \code{\link{ReconcileTableOracle}}, \code{\link{CreateIngestionDashboard}}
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
#' reconciliationTab <- CreateDashboardReconciliation(
#'   loadEvents = loadEvents,
#'   tableNames = tableNames
#' )
#' }
#'
#' @export
CreateDashboardReconciliation <- function(loadEvents, tableNames){

  ## Calcula as checagens de cada evento; R1 e R4 interrompem o pipeline, entao valem com o
  ## manifesto
  loadEvents <- loadEvents |>
    mutate(
      HAS_MANIFEST = !is.na(ID_DI_LOAD_MANIFEST),
      CHECK_R1 = fifelse(HAS_MANIFEST, "OK", "PENDING"),
      CHECK_R2 = fcase(
        !HAS_MANIFEST, "PENDING",
        TOTAL_ROW_COUNT == VALID_ROW_COUNT + REJECTED_ROW_COUNT, "OK",
        default = "FAIL"
      ),
      CHECK_R3 = fcase(
        !HAS_MANIFEST, "PENDING",
        LOADED_ROW_COUNT == VALID_ROW_COUNT, "OK",
        default = "FAIL"
      ),
      CHECK_R4 = CHECK_R1,
      MONTH = str_sub(DATA_REFERENCIA, 1L, 7L),
      REJECTED_PCT = 100 * REJECTED_ROW_COUNT / TOTAL_ROW_COUNT
    )

  ## Define simbolos, classes e titulos das checagens

  # Simbolo e classe de cada resultado
  checkSymbols <- c(OK = "✓", FAIL = "✗", PENDING = "—")

  # Classe de cada resultado
  checkClasses <- c(OK = "good", FAIL = "critical", PENDING = "neutral")

  # Titulo de cada checagem
  checkTitles <- c(
    CHECK_R1 = "R1: linhas lidas consecutivas, de 1 à última",
    CHECK_R2 = "R2: lidas = válidas + rejeitadas",
    CHECK_R3 = "R3: válidas = linhas na partição",
    CHECK_R4 = "R4: o segmento do lote pertence à tabela final"
  )

  # Colunas das checagens
  checkColumns <- names(checkTitles)

  ## Monta a definicao de coluna de cada checagem
  checkDefs <- map(
    .x = set_names(checkColumns),
    .f = function(checkColumn){
      colDef(
        name = str_remove(checkTitles[[checkColumn]], ":.*$"),
        width = 60,
        align = "center",
        header = function(columnName) span(title = checkTitles[[checkColumn]], columnName),
        cell = function(checkValue){
          span(
            class = paste0("gi-check is-", checkClasses[[checkValue]]),
            title = checkTitles[[checkColumn]],
            checkSymbols[[checkValue]]
          )
        }
      )
    }
  )

  ## Monta um bloco por tabela
  reconciliationTab <- CreateDashboardTablePanels(
    tableNames = tableNames,
    createTablePanel = function(tableName){

      # Eventos da tabela, do mais recente ao mais antigo
      tableEvents <- loadEvents |>
        filter(TABLE_NAME == tableName) |>
        arrange(desc(CREATED_AT))

      # Versao vigente de cada mes, em ordem de mes
      currentEvents <- tableEvents |>
        filter(IS_CURRENT == 1, HAS_MANIFEST) |>
        arrange(MONTH)

      # Checagens com falha em todos os eventos
      failedChecks <- sum(unlist(select(tableEvents, all_of(checkColumns))) == "FAIL")

      ## Calcula os indicadores da tabela

      # Cor das checagens: critica quando houver falha
      checkStatus <- "good"

      # Com checagem falha, a cor vira critica
      if(failedChecks > 0L){
        checkStatus <- "critical"
      }

      # Indicadores
      tableKpis <- div(
        class = "gi-kpis",
        CreateDashboardKpi(
          kpiLabel  = "Meses reconciliados",
          kpiValue  = nrow(currentEvents),
          kpiStatus = "good"
        ),
        CreateDashboardKpi(
          kpiLabel  = "Checagens com falha",
          kpiValue  = failedChecks,
          kpiNote   = "R1 a R4",
          kpiStatus = checkStatus
        ),
        CreateDashboardKpi(
          kpiLabel  = "Linhas no último mês",
          kpiValue  = FormatDashboardNumber(last(currentEvents$LOADED_ROW_COUNT)),
          kpiNote   = last(currentEvents$MONTH),
          kpiStatus = "neutral"
        ),
        CreateDashboardKpi(
          kpiLabel  = "Média mensal",
          kpiValue  = FormatDashboardNumber(mean(currentEvents$LOADED_ROW_COUNT)),
          kpiNote   = "linhas carregadas",
          kpiStatus = "neutral"
        )
      )

      # Sem mes vigente, so os indicadores
      if(nrow(currentEvents) == 0L){

        # Monta cabecalho e indicadores da tabela sem mes vigente
        emptyPanel <- tagList(div(class = "gi-page-head", h2(tableName)), tableKpis)

        # Retorna o painel sem mes vigente
        return(emptyPanel)
      }

      ## Monta os graficos por mes

      # Linhas validas e rejeitadas por mes
      volumeChart <- currentEvents |>
        e_charts(MONTH, height = "300px", width = "100%") |>
        e_bar(VALID_ROW_COUNT, name = "Válidas (carregadas)", stack = "linhas") |>
        e_bar(
          REJECTED_ROW_COUNT,
          name = "Rejeitadas",
          stack = "linhas",
          itemStyle = list(borderRadius = c(4, 4, 0, 0))
        ) |>
        e_color(ConfigGet("report_palette")[c(1, 8)]) |>
        e_tooltip(trigger = "axis") |>
        e_legend(bottom = 0) |>
        e_grid(left = 8, right = 16, top = 16, bottom = 40, containLabel = TRUE)

      # Percentual rejeitado por mes
      rejectedChart <- currentEvents |>
        e_charts(MONTH, height = "300px", width = "100%") |>
        e_line(
          REJECTED_PCT,
          name = "% rejeitadas",
          symbolSize = 8,
          lineStyle = list(width = 2),
          areaStyle = list(opacity = 0.08)
        ) |>
        e_color(ConfigGet("report_palette")[[8L]]) |>
        e_tooltip(trigger = "axis") |>
        e_legend(show = FALSE) |>
        e_grid(left = 8, right = 16, top = 16, bottom = 24, containLabel = TRUE)

      ## Monta a tabela das checagens de cada evento

      # Celula de contagem de linhas
      rowCountCell <- function(rowCount) FormatDashboardNumber(rowCount)

      # Tabela dos eventos
      checkTable <- reactable(
        data = tableEvents |>
          select(
            MONTH, CREATED_AT, TOTAL_ROW_COUNT, VALID_ROW_COUNT, REJECTED_ROW_COUNT,
            LOADED_ROW_COUNT, all_of(checkColumns)
          ),
        columns = c(
          list(
            MONTH = colDef(name = "Mês", width = 85),
            CREATED_AT = colDef(name = "Evento", width = 160),
            TOTAL_ROW_COUNT = colDef(name = "Lidas", align = "right", cell = rowCountCell),
            VALID_ROW_COUNT = colDef(name = "Válidas", align = "right", cell = rowCountCell),
            REJECTED_ROW_COUNT = colDef(name = "Rejeitadas", align = "right", cell = rowCountCell),
            LOADED_ROW_COUNT = colDef(name = "Na partição", align = "right", cell = rowCountCell)
          ),
          checkDefs
        ),
        highlight = TRUE,
        compact = TRUE,
        defaultPageSize = 12
      )

      # Nota das regras
      checkNote <- paste(
        "R1 e R4 interrompem o pipeline; R2 e R3 também são CHECK do DI_LOAD_MANIFEST.",
        "Passe o mouse sobre a coluna para ver a regra"
      )

      # Monta cabecalho, indicadores, graficos e tabela da tabela
      tablePanel <- tagList(
        div(
          class = "gi-page-head",
          h2(tableName),
          div(class = "gi-meta", "Versão vigente de cada mês; checagens de todos os eventos")
        ),
        tableKpis,
        layout_columns(
          fill = FALSE,
          col_widths = c(7, 5),
          card(card_header("Linhas por mês"), card_body(volumeChart)),
          card(card_header("% de linhas rejeitadas por mês"), card_body(rejectedChart))
        ),
        card(
          card_header("Reconciliação de cada evento", span(class = "gi-card-note", checkNote)),
          card_body(checkTable)
        )
      )

      # Retorna o painel da tabela
      return(tablePanel)
    }
  )

  # Retorna a aba de reconciliacao
  return(reconciliationTab)
}
####
## Fim
#
