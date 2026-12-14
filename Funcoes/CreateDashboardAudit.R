#' @title Montar a aba de auditoria do painel
#'
#' @usage
#' CreateDashboardAudit(ingestionHistory, tableNames)
#'
#' @description
#' Monta a aba do painel de ingestão com os apontamentos de cada tabela: contagem por
#' regra, combinações de apontamentos na mesma linha (UpSet) e amostra das linhas com
#' apontamento.
#'
#' @details
#' As regras dos apontamentos seguem uma ordem fixa, para que a cor de cada regra seja a
#' mesma em todas as tabelas; a paleta se repete quando tem menos cores que regras. Cada
#' tabela tem um bloco próprio, exibido pelo seletor de tabela do painel; tabela sem
#' apontamento mostra um painel informativo.
#'
#' O painel é de acompanhamento e é gerado pela \code{\link{IngestCurrent}} quando
#' \code{resultPanel = TRUE}.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(CreateDashboardAudit, code = FALSE), "CreateDashboardAudit")`
#'
#' @param ingestionHistory Lista devolvida por \code{\link{ReadIngestionHistory}}, com
#'   as entregas, a contagem dos apontamentos, as combinações de apontamentos e a amostra
#'   das linhas com apontamento.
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

  ## Define as regras dos apontamentos em ordem fixa, para a cor seguir a regra em todas as
  ## tabelas

  # Rotulo de cada regra, na ordem do pipeline
  ruleLabels <- c(
    FIELD_COUNT = "Quantidade de campos",
    ENCODING = "Codificação",
    CONVERSION = "Conversão de tipo",
    DATA_REFERENCIA = "Mês de referência",
    DUPLICATE_KEY = "Chave repetida",
    NOT_NULL = "Não nulo",
    LENGTH = "Tamanho máximo",
    PRECISION = "Precisão",
    CHECK = "Domínio (CHECK)"
  )

  # Cor de cada regra; a paleta se repete quando tem menos cores que regras
  ruleColors <- set_names(
    rep_len(ConfigGet("report_palette"), length(ruleLabels)),
    names(ruleLabels)
  )

  ## Monta um bloco por tabela
  auditTab <- CreateDashboardTablePanels(
    tableNames = tableNames,
    createTablePanel = function(tableName){

      ## Le os apontamentos da entrega vigente de cada mes

      # Apontamentos da tabela, com o mes
      tableAudit <- ingestionHistory$auditSummary |>
        filter(TABLE_NAME == tableName, IS_CURRENT == 1) |>
        mutate(MONTH = str_sub(DATA_REFERENCIA, 1L, 7L))

      # Entregas vigentes da tabela
      tableManifests <- ingestionHistory$ingestManifests |>
        filter(TABLE_NAME == tableName, IS_CURRENT == 1)

      # Linhas rejeitadas e lidas na versao vigente
      rejectedRows <- sum(tableManifests$REJECTED_ROW_COUNT)

      # Linhas lidas na versao vigente
      totalRows <- sum(tableManifests$TOTAL_ROW_COUNT)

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
        ),
        CreateDashboardKpi(
          kpiLabel = "Apontamentos",
          kpiValue = FormatDashboardNumber(sum(tableAudit$QTD_LINES)),
          kpiNote = "linha × regra",
          kpiStatus = "neutral"
        ),
        CreateDashboardKpi(
          kpiLabel = "Meses com rejeição",
          kpiValue = n_distinct(tableAudit$MONTH),
          kpiNote = paste("de", nrow(tableManifests), "meses"),
          kpiStatus = "neutral"
        ),
        CreateDashboardKpi(
          kpiLabel = "Regras violadas",
          kpiValue = n_distinct(tableAudit$RULE),
          kpiStatus = "neutral"
        )
      )

      # Sem linha reprovada, so os indicadores e a mensagem
      if(nrow(tableAudit) == 0L){

        # Monta indicadores e mensagem de tabela sem linha reprovada
        emptyPanel <- tagList(
          div(class = "gi-page-head", h2(tableName)),
          tableKpis,
          card(card_body(div(class = "gi-empty", "Nenhuma linha com apontamento no histórico.")))
        )

        # Retorna o painel sem reprovacao
        return(emptyPanel)
      }

      ## Monta o grafico de apontamentos por mes e regra

      # Uma linha por mes e uma coluna por regra
      monthRules <- tableAudit |>
        group_by(MONTH, RULE) |>
        summarise(QTD_LINES = sum(QTD_LINES), .groups = "drop") |>
        pivot_wider(
          names_from = RULE,
          values_from = QTD_LINES,
          values_fill = 0
        ) |>
        arrange(MONTH)

      # Regras presentes, na ordem fixa
      shownRules <- intersect(names(ruleLabels), names(monthRules))

      # Barras empilhadas, uma serie por regra
      monthChart <- reduce(
        .x = shownRules,
        .f = function(auditChart, ruleName){
          e_bar_(
            auditChart,
            ruleName,
            name = ruleLabels[[ruleName]],
            stack = "apontamentos"
          )
        },
        .init = e_charts(monthRules, MONTH, height = "300px", width = "100%")
      ) |>
        e_color(unname(ruleColors[shownRules])) |>
        e_tooltip(trigger = "axis") |>
        e_legend(bottom = 0) |>
        e_grid(left = 8, right = 16, top = 16, bottom = 72, containLabel = TRUE)

      ## Monta o grafico dos apontamentos na mesma linha (UpSet)

      # Linhas por combinacao exata de apontamentos
      combinationCounts <- ingestionHistory$auditCombinations |>
        filter(TABLE_NAME == tableName, IS_CURRENT == 1) |>
        group_by(FINDING_SET) |>
        summarise(QTD_LINES = sum(QTD_LINES), .groups = "drop")

      # Apontamentos de cada combinacao
      combinationSets <- str_split(combinationCounts$FINDING_SET, fixed("|"))

      # Todos os apontamentos, em ordem
      findingNames <- sort(unique(unlist(combinationSets)))

      # Uma coluna logica por apontamento e o peso de cada combinacao
      dataMembership <- map(
        .x = set_names(findingNames),
        .f = function(findingName){
          map_lgl(
            .x = combinationSets,
            .f = function(lineSet) findingName %in% lineSet
          )
        }
      ) |>
        as_tibble() |>
        mutate(QTD_LINES = combinationCounts$QTD_LINES)

      # Grafico UpSet
      upsetChart <- PlotUpSet(
        dataMembership = dataMembership,
        countColumn = "QTD_LINES",
        countLabel = "Linhas",
        maxIntersections = 30L,
        dirAssets = "gpc.gerais/Recursos/upset"
      )

      ## Monta a tabela de apontamentos por regra em todo o historico vigente

      # Linhas, meses e ultimo mes de cada regra, constraint e coluna
      constraintRows <- tableAudit |>
        group_by(RULE, CONSTRAINT_NAME, COLUMN_NAME) |>
        summarise(
          QTD_LINES = sum(QTD_LINES),
          MONTH_COUNT = n_distinct(MONTH),
          LAST_MONTH = max(MONTH),
          .groups = "drop"
        )

      # Maior quantidade de linhas, base das barras
      maxLines <- max(constraintRows$QTD_LINES)

      # Tabela das restricoes
      constraintTable <- reactable(
        data = constraintRows,
        columns = list(
          RULE = colDef(
            name = "Regra",
            minWidth = 130,
            cell = function(ruleName) ruleLabels[[ruleName]]
          ),
          CONSTRAINT_NAME = colDef(
            name = "Constraint",
            minWidth = 240,
            cell = function(constraintName){
              span(class = "gi-mono", fcoalesce(as.character(constraintName), "—"))
            }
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
                maxValue = maxLines,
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

      ## Monta a amostra das linhas com apontamento, com o valor observado

      # Linhas da tabela, com o mes e a versao
      tableSample <- ingestionHistory$auditSample |>
        filter(TABLE_NAME == tableName) |>
        mutate(
          MONTH = str_sub(DATA_REFERENCIA, 1L, 7L),
          VERSION = fifelse(IS_CURRENT == 1, "Vigente", "Não vigente")
        ) |>
        select(MONTH, VERSION, LINE_NUMBER, RULE, COLUMN_NAME, OBSERVED_VALUE, CONSTRAINT_NAME)

      # Tabela da amostra
      sampleTable <- reactable(
        data = tableSample,
        columns = list(
          MONTH = colDef(name = "Mês", width = 85),
          VERSION = colDef(name = "Versão", width = 105),
          LINE_NUMBER = colDef(name = "Linha", width = 80, align = "right"),
          RULE = colDef(
            name = "Regra",
            minWidth = 130,
            cell = function(ruleName) ruleLabels[[ruleName]]
          ),
          COLUMN_NAME = colDef(
            name = "Coluna",
            minWidth = 120,
            cell = function(columnName) fcoalesce(as.character(columnName), "—")
          ),
          OBSERVED_VALUE = colDef(
            name = "Valor observado",
            minWidth = 200,
            cell = function(observedValue){
              span(class = "gi-mono", fcoalesce(as.character(observedValue), "(nulo)"))
            }
          ),
          CONSTRAINT_NAME = colDef(
            name = "Constraint",
            minWidth = 170,
            cell = function(constraintName){
              span(class = "gi-mono", fcoalesce(as.character(constraintName), "—"))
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
        "até", ConfigGet("report_audit_sample_lines"), "linhas por entrega, todo o histórico"
      )

      # Monta cabecalho, indicadores, graficos e tabelas da tabela
      tablePanel <- tagList(
        div(
          class = "gi-page-head",
          h2(tableName),
          div(class = "gi-meta", "DI_INGEST_AUDIT, entrega vigente de cada mês")
        ),
        tableKpis,
        layout_columns(
          fill = FALSE,
          col_widths = c(5, 7),
          card(card_header("Apontamentos por mês e regra"), card_body(monthChart)),
          card(card_header("Regras violadas"), card_body(constraintTable))
        ),
        card(
          card_header(
            "Apontamentos na mesma linha",
            span(
              class = "gi-card-note",
              "UpSet: cada coluna é uma combinação exata; passe o mouse para destacar"
            )
          ),
          card_body(upsetChart)
        ),
        card(
          card_header(
            "Amostra das linhas com apontamento",
            span(class = "gi-card-note", sampleNote)
          ),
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
