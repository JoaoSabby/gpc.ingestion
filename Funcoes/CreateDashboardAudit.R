#' @title Montar a aba de auditoria do painel
#'
#' @usage
#' CreateDashboardAudit(ingestionHistory, tableNames)
#'
#' @description
#' Monta a aba do painel de ingestão com as reprovações de cada tabela: contagem por
#' tipo de restrição, combinações de restrições violadas na mesma linha (UpSet) e
#' amostra das linhas reprovadas.
#'
#' @details
#' Os tipos de restrição seguem uma ordem fixa, para que a cor de cada tipo seja a
#' mesma em todas as tabelas. Cada tabela tem um bloco próprio, exibido pelo seletor de
#' tabela do painel; tabela sem reprovação mostra um painel informativo.
#'
#' O painel é de acompanhamento e, por ora, não é chamado pela IngestCurrent.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(CreateDashboardAudit, code = FALSE), "CreateDashboardAudit")`
#'
#' @param ingestionHistory Lista devolvida por \code{\link{ReadIngestionHistory}}, com
#'   as agregações das não conformidades, as combinações de restrições e a amostra das
#'   linhas reprovadas.
#' @param tableNames Vetor de caracteres com os nomes das tabelas, na ordem do seletor.
#'
#' @return Objeto \code{htmltools} com o conteúdo da aba.
#'
#' @seealso \code{\link{CreateIngestionDashboard}},
#'   \code{\link{CreateDashboardTablePanels}}, \code{\link{PlotUpSet}}
#'
#' @references
#' Lex, A., Gehlenborg, N., Strobelt, H., Vuillemot, R. e Pfister, H. (2014). UpSet:
#' Visualization of Intersecting Sets. IEEE Transactions on Visualization and Computer
#' Graphics, 20(12), 1983-1992. \url{https://doi.org/10.1109/TVCG.2014.2346248}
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
#' auditTab <- CreateDashboardAudit(
#'   ingestionHistory = ingestionHistory,
#'   tableNames = tableNames
#' )
#' }
#'
#' @export
CreateDashboardAudit <- function(ingestionHistory, tableNames){

  ## Define os tipos de restricao em ordem fixa, para a cor seguir o tipo em todas as tabelas

  # Rotulo de cada tipo de restricao
  constraintTypes <- c(
    FIELD_COUNT = "Quantidade de campos",
    NOT_NULL    = "Não nulo",
    DATA_TYPE   = "Tipo de dado",
    MAX_LENGTH  = "Tamanho máximo",
    CHECK       = "Domínio (CHECK)"
  )

  # Cor de cada tipo de restricao
  typeColors <- set_names(
    ConfigGet("report_palette")[seq_along(constraintTypes)],
    names(constraintTypes)
  )

  ## Monta um bloco por tabela
  auditTab <- CreateDashboardTablePanels(
    tableNames = tableNames,
    createTablePanel = function(tableName){

      ## Le as nao conformidades da versao vigente de cada mes

      # Nao conformidades da tabela; os avisos de layout ficam a parte
      tableAudit <- ingestionHistory$auditSummary |>
        filter(TABLE_NAME == tableName, IS_CURRENT == 1)

      # Somente os erros, com o mes
      errorAudit <- tableAudit |>
        filter(SEVERITY == "ERROR") |>
        mutate(MONTH = str_sub(DATA_REFERENCIA, 1L, 7L))

      # Eventos vigentes da tabela
      tableEvents <- ingestionHistory$loadEvents |>
        filter(TABLE_NAME == tableName, IS_CURRENT == 1)

      # Linhas rejeitadas e lidas na versao vigente
      rejectedRows <- sum(tableEvents$REJECTED_ROW_COUNT, na.rm = TRUE)

      # Linhas lidas na versao vigente
      totalRows <- sum(tableEvents$TOTAL_ROW_COUNT, na.rm = TRUE)

      ## Calcula os indicadores da tabela

      # Percentual rejeitado; sem linhas lidas fica ausente
      rejectedPct <- NA_real_

      # Com linhas lidas, calcula o percentual
      if(totalRows > 0){
        rejectedPct <- 100 * rejectedRows / totalRows
      }

      # Cor das rejeitadas: alerta quando houver alguma
      rejectedStatus <- "good"

      # Com linha rejeitada, a cor vira alerta
      if(rejectedRows > 0){
        rejectedStatus <- "warning"
      }

      # Indicadores da tabela
      tableKpis <- div(
        class = "gi-kpis",
        CreateDashboardKpi(
          kpiLabel  = "Linhas rejeitadas",
          kpiValue  = FormatDashboardNumber(rejectedRows),
          kpiNote   = paste0(
            FormatDashboardNumber(
              numberValue   = rejectedPct,
              decimalDigits = 2L
            ),
            "% das lidas"
          ),
          kpiStatus = rejectedStatus
        ),
        CreateDashboardKpi(
          kpiLabel  = "Violações",
          kpiValue  = FormatDashboardNumber(sum(errorAudit$QTD_LINES)),
          kpiNote   = "linha × restrição",
          kpiStatus = "neutral"
        ),
        CreateDashboardKpi(
          kpiLabel  = "Meses com rejeição",
          kpiValue  = n_distinct(errorAudit$MONTH),
          kpiNote   = paste("de", nrow(tableEvents), "meses"),
          kpiStatus = "neutral"
        ),
        CreateDashboardKpi(
          kpiLabel  = "Restrições violadas",
          kpiValue  = n_distinct(errorAudit$CONSTRAINT_NAME),
          kpiStatus = "neutral"
        ),
        CreateDashboardKpi(
          kpiLabel  = "Colunas extras no layout",
          kpiValue  = sum(tableAudit$SEVERITY == "WARNING"),
          kpiNote   = "aviso, sem rejeição",
          kpiStatus = "neutral"
        )
      )

      # Sem linha reprovada, so os indicadores e a mensagem
      if(nrow(errorAudit) == 0L){

        # Monta indicadores e mensagem de tabela sem linha reprovada
        emptyPanel <- tagList(
          div(class = "gi-page-head", h2(tableName)),
          tableKpis,
          card(card_body(div(class = "gi-empty", "Nenhuma linha reprovada no histórico.")))
        )

        # Retorna o painel sem reprovacao
        return(emptyPanel)
      }

      ## Monta o grafico de violacoes por mes e tipo de restricao

      # Uma linha por mes e uma coluna por tipo de restricao
      monthTypes <- errorAudit |>
        group_by(MONTH, CONSTRAINT_TYPE) |>
        summarise(QTD_LINES = sum(QTD_LINES), .groups = "drop") |>
        pivot_wider(
          names_from  = CONSTRAINT_TYPE,
          values_from = QTD_LINES,
          values_fill = 0
        ) |>
        arrange(MONTH)

      # Tipos presentes, na ordem fixa
      shownTypes <- intersect(names(constraintTypes), names(monthTypes))

      # Barras empilhadas, uma serie por tipo
      monthChart <- reduce(
        .x = shownTypes,
        .f = function(auditChart, constraintType){
          e_bar_(
            auditChart,
            constraintType,
            name = constraintTypes[[constraintType]],
            stack = "violacoes"
          )
        },
        .init = e_charts(monthTypes, MONTH, height = "300px", width = "100%")
      ) |>
        e_color(unname(typeColors[shownTypes])) |>
        e_tooltip(trigger = "axis") |>
        e_legend(bottom = 0) |>
        e_grid(left = 8, right = 16, top = 16, bottom = 72, containLabel = TRUE)

      ## Monta o grafico das restricoes violadas na mesma linha (UpSet)

      # Linhas por combinacao exata de restricoes
      combinationCounts <- ingestionHistory$auditCombinations |>
        filter(TABLE_NAME == tableName, IS_CURRENT == 1) |>
        group_by(CONSTRAINT_SET) |>
        summarise(QTD_LINES = sum(QTD_LINES), .groups = "drop")

      # Restricoes de cada combinacao
      combinationSets <- str_split(combinationCounts$CONSTRAINT_SET, fixed("|"))

      # Todas as restricoes, em ordem
      constraintNames <- sort(unique(unlist(combinationSets)))

      # Uma coluna logica por restricao e o peso de cada combinacao
      dataMembership <- map(
        .x = set_names(constraintNames),
        .f = function(constraintName){
          map_lgl(
            .x = combinationSets,
            .f = function(lineSet) constraintName %in% lineSet
          )
        }
      ) |>
        as_tibble() |>
        mutate(QTD_LINES = combinationCounts$QTD_LINES)

      # Grafico UpSet
      upsetChart <- PlotUpSet(
        dataMembership   = dataMembership,
        countColumn      = "QTD_LINES",
        countLabel       = "Linhas",
        maxIntersections = 30L,
        dirAssets        = "gpc.gerais/Recursos/upset"
      )

      ## Monta a tabela de violacoes por restricao em todo o historico vigente

      # Linhas, meses e ultimo mes de cada restricao e coluna
      constraintRows <- errorAudit |>
        group_by(CONSTRAINT_NAME, CONSTRAINT_TYPE, COLUMN_NAME) |>
        summarise(
          QTD_LINES   = sum(QTD_LINES),
          MONTH_COUNT = n_distinct(MONTH),
          LAST_MONTH  = max(MONTH),
          .groups = "drop"
        )

      # Maior quantidade de linhas, base das barras
      maxLines <- max(constraintRows$QTD_LINES)

      # Tabela das restricoes
      constraintTable <- reactable(
        data = constraintRows,
        columns = list(
          CONSTRAINT_NAME = colDef(
            name = "Restrição",
            minWidth = 240,
            cell = function(constraintName) span(class = "gi-mono", constraintName)
          ),
          CONSTRAINT_TYPE = colDef(
            name = "Tipo",
            minWidth = 130,
            cell = function(constraintType) constraintTypes[[constraintType]]
          ),
          COLUMN_NAME = colDef(
            name = "Coluna",
            minWidth = 130,
            cell = function(columnName) fcoalesce(as.character(columnName), "—")
          ),
          QTD_LINES = colDef(
            name = "Linhas",
            minWidth = 140,
            defaultSortOrder = "desc",
            cell = function(lineCount){
              CreateDashboardBarCell(
                cellValue = lineCount,
                maxValue  = maxLines,
                cellLabel = FormatDashboardNumber(lineCount),
                barStatus = "critical"
              )
            }
          ),
          MONTH_COUNT = colDef(name = "Meses", width = 80, align = "right"),
          LAST_MONTH = colDef(name = "Último mês", width = 105)
        ),
        defaultSorted = list(QTD_LINES = "desc"),
        highlight = TRUE,
        compact = TRUE,
        defaultPageSize = 10
      )

      ## Monta a amostra das linhas reprovadas, com o valor observado

      # Linhas da tabela, com o mes e a versao
      tableSample <- ingestionHistory$auditSample |>
        filter(TABLE_NAME == tableName) |>
        mutate(
          MONTH = str_sub(DATA_REFERENCIA, 1L, 7L),
          VERSION = fifelse(IS_CURRENT == 1, "Vigente", "Substituída")
        ) |>
        select(MONTH, VERSION, LINE_NUMBER, CONSTRAINT_NAME, COLUMN_NAME, OBSERVED_VALUE)

      # Tabela da amostra
      sampleTable <- reactable(
        data = tableSample,
        columns = list(
          MONTH = colDef(name = "Mês", width = 85),
          VERSION = colDef(name = "Versão", width = 105),
          LINE_NUMBER = colDef(name = "Linha", width = 80, align = "right"),
          CONSTRAINT_NAME = colDef(
            name = "Restrição",
            minWidth = 170,
            cell = function(constraintName) span(class = "gi-mono", constraintName)
          ),
          COLUMN_NAME = colDef(name = "Coluna", minWidth = 120),
          OBSERVED_VALUE = colDef(
            name = "Valor observado",
            minWidth = 200,
            cell = function(observedValue){
              span(class = "gi-mono", fcoalesce(as.character(observedValue), "(nulo)"))
            }
          )
        ),
        defaultSorted = list(MONTH = "desc", LINE_NUMBER = "asc"),
        searchable = TRUE,
        filterable = TRUE,
        highlight = TRUE,
        compact = TRUE,
        defaultPageSize = 10
      )

      # Nota da amostra
      sampleNote <- paste(
        "até", ConfigGet("report_audit_sample_lines"), "linhas por evento, todo o histórico"
      )

      # Monta cabecalho, indicadores, graficos e tabelas da tabela
      tablePanel <- tagList(
        div(
          class = "gi-page-head",
          h2(tableName),
          div(class = "gi-meta", "DI_LOAD_AUDIT, versão vigente de cada mês")
        ),
        tableKpis,
        layout_columns(
          fill = FALSE,
          col_widths = c(5, 7),
          card(card_header("Violações por mês e tipo de restrição"), card_body(monthChart)),
          card(card_header("Restrições violadas"), card_body(constraintTable))
        ),
        card(
          card_header(
            "Restrições violadas juntas na mesma linha",
            span(
              class = "gi-card-note",
              "UpSet: cada coluna é uma combinação exata; passe o mouse para destacar"
            )
          ),
          card_body(upsetChart)
        ),
        card(
          card_header("Amostra das linhas reprovadas", span(class = "gi-card-note", sampleNote)),
          card_body(sampleTable)
        )
      )

      # Retorna o painel da tabela
      return(tablePanel)
    }
  )

  # Retorna a aba de auditoria
  return(auditTab)
}
####
## Fim
#
