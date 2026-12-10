CreateDashboardAudit <- function(ingestionHistory, tableNames, pipelineConfig){

  ## Tipos de restricao em ordem fixa, para a cor seguir o tipo em todas as tabelas
  constraintTypes <- c(
    FIELD_COUNT = "Quantidade de campos", NOT_NULL = "Não nulo", DATA_TYPE = "Tipo de dado",
    MAX_LENGTH = "Tamanho máximo", CHECK = "Domínio (CHECK)"
  )
  typeColors <- setNames(pipelineConfig$report_palette[seq_along(constraintTypes)],
    names(constraintTypes))
  loadEvents <- ingestionHistory$loadEvents

  CreateDashboardTablePanels(tableNames, function(tableName){

    ## Nao conformidades da versao vigente de cada mes; os avisos de layout ficam a parte
    tableAudit <- ingestionHistory$auditSummary[
      ingestionHistory$auditSummary$TABLE_NAME == tableName &
        ingestionHistory$auditSummary$IS_CURRENT == 1, , drop = FALSE
    ]
    errorAudit <- tableAudit[tableAudit$SEVERITY == "ERROR", , drop = FALSE]
    errorAudit$MONTH <- substr(errorAudit$DATA_REFERENCIA, 1, 7)
    tableEvents <- loadEvents[loadEvents$TABLE_NAME == tableName & loadEvents$IS_CURRENT == 1, ,
      drop = FALSE]
    rejectedRows <- sum(tableEvents$REJECTED_ROW_COUNT, na.rm = TRUE)
    totalRows <- sum(tableEvents$TOTAL_ROW_COUNT, na.rm = TRUE)

    ## Indicadores da tabela
    tableKpis <- div(
      class = "gi-kpis",
      CreateDashboardKpi("Linhas rejeitadas", FormatDashboardNumber(rejectedRows),
        sprintf("%s%% das lidas", FormatDashboardNumber(
          if(totalRows > 0) 100 * rejectedRows / totalRows else NA, 2L
        )), if(rejectedRows > 0) "warning" else "good"),
      CreateDashboardKpi("Violações", FormatDashboardNumber(sum(errorAudit$QTD_LINES)),
        "linha × restrição", "neutral"),
      CreateDashboardKpi("Meses com rejeição", length(unique(errorAudit$MONTH)),
        sprintf("de %d meses", nrow(tableEvents)), "neutral"),
      CreateDashboardKpi("Restrições violadas", length(unique(errorAudit$CONSTRAINT_NAME)),
        kpiStatus = "neutral"),
      CreateDashboardKpi("Colunas extras no layout", sum(tableAudit$SEVERITY == "WARNING"),
        "aviso, sem rejeição", "neutral")
    )
    if(nrow(errorAudit) == 0L){
      return(tagList(
        div(class = "gi-page-head", h2(tableName)),
        tableKpis,
        card(card_body(div(class = "gi-empty", "Nenhuma linha reprovada no histórico.")))
      ))
    }

    ## Violacoes por mes e tipo de restricao
    monthTypes <- as.data.frame.matrix(xtabs(QTD_LINES ~ MONTH + CONSTRAINT_TYPE, errorAudit))
    shownTypes <- intersect(names(constraintTypes), names(monthTypes))
    monthTypes$MONTH <- rownames(monthTypes)
    monthChart <- Reduce(
      function(auditChart, constraintType){
        e_bar_(auditChart, constraintType, name = constraintTypes[[constraintType]],
          stack = "violacoes")
      },
      shownTypes,
      e_charts(monthTypes, MONTH, height = "300px", width = "100%")
    ) |>
      e_color(unname(typeColors[shownTypes])) |>
      e_tooltip(trigger = "axis") |>
      e_legend(bottom = 0) |>
      e_grid(left = 8, right = 16, top = 16, bottom = 72, containLabel = TRUE)

    ## Combinacoes de restricoes violadas na mesma linha (UpSet)
    tableCombinations <- ingestionHistory$auditCombinations[
      ingestionHistory$auditCombinations$TABLE_NAME == tableName &
        ingestionHistory$auditCombinations$IS_CURRENT == 1, , drop = FALSE
    ]
    combinationCounts <- rowsum(tableCombinations$QTD_LINES, tableCombinations$CONSTRAINT_SET)
    combinationSets <- strsplit(rownames(combinationCounts), "|", fixed = TRUE)
    constraintNames <- sort(unique(unlist(combinationSets)))
    dataMembership <- as.data.frame(
      lapply(setNames(constraintNames, constraintNames), function(constraintName){
        vapply(combinationSets, function(lineSet) constraintName %in% lineSet, logical(1))
      }),
      check.names = FALSE
    )
    dataMembership$QTD_LINES <- combinationCounts[, 1]
    upsetChart <- PlotUpSet(
      dataMembership,
      countColumn = "QTD_LINES",
      countLabel = "Linhas",
      maxIntersections = 30L,
      dirAssets = "gpc.gerais/Recursos/upset"
    )

    ## Violacoes por restricao em todo o historico vigente
    constraintRows <- unique(errorAudit[c("CONSTRAINT_NAME", "CONSTRAINT_TYPE", "COLUMN_NAME")])
    constraintKey <- paste(errorAudit$CONSTRAINT_NAME, errorAudit$COLUMN_NAME)
    rowKey <- paste(constraintRows$CONSTRAINT_NAME, constraintRows$COLUMN_NAME)
    constraintRows$QTD_LINES <- as.numeric(tapply(errorAudit$QTD_LINES, constraintKey, sum)[rowKey])
    constraintRows$MONTH_COUNT <- as.numeric(
      tapply(errorAudit$MONTH, constraintKey, function(x) length(unique(x)))[rowKey]
    )
    constraintRows$LAST_MONTH <- as.character(tapply(errorAudit$MONTH, constraintKey, max)[rowKey])
    maxLines <- max(constraintRows$QTD_LINES)
    constraintTable <- reactable(
      constraintRows,
      columns = list(
        CONSTRAINT_NAME = colDef(name = "Restrição", minWidth = 240,
          cell = function(constraintName) span(class = "gi-mono", constraintName)),
        CONSTRAINT_TYPE = colDef(name = "Tipo", minWidth = 130,
          cell = function(constraintType) constraintTypes[[constraintType]]),
        COLUMN_NAME = colDef(name = "Coluna", minWidth = 130,
          cell = function(columnName) if(is.na(columnName)) "—" else columnName),
        QTD_LINES = colDef(name = "Linhas", minWidth = 140, defaultSortOrder = "desc",
          cell = function(lineCount){
            CreateDashboardBarCell(lineCount, maxLines, FormatDashboardNumber(lineCount),
              "critical")
          }),
        MONTH_COUNT = colDef(name = "Meses", width = 80, align = "right"),
        LAST_MONTH = colDef(name = "Último mês", width = 105)
      ),
      defaultSorted = list(QTD_LINES = "desc"),
      highlight = TRUE,
      compact = TRUE,
      defaultPageSize = 10
    )

    ## Amostra das linhas reprovadas, com o valor observado
    auditSample <- ingestionHistory$auditSample
    tableSample <- auditSample[auditSample$TABLE_NAME == tableName, , drop = FALSE]
    tableSample$MONTH <- substr(tableSample$DATA_REFERENCIA, 1, 7)
    tableSample$VERSION <- ifelse(tableSample$IS_CURRENT == 1, "Vigente", "Substituída")
    sampleTable <- reactable(
      tableSample[c("MONTH", "VERSION", "LINE_NUMBER", "CONSTRAINT_NAME", "COLUMN_NAME",
        "OBSERVED_VALUE")],
      columns = list(
        MONTH = colDef(name = "Mês", width = 85),
        VERSION = colDef(name = "Versão", width = 105),
        LINE_NUMBER = colDef(name = "Linha", width = 80, align = "right"),
        CONSTRAINT_NAME = colDef(name = "Restrição", minWidth = 170,
          cell = function(constraintName) span(class = "gi-mono", constraintName)),
        COLUMN_NAME = colDef(name = "Coluna", minWidth = 120),
        OBSERVED_VALUE = colDef(name = "Valor observado", minWidth = 200,
          cell = function(observedValue){
            span(class = "gi-mono", if(is.na(observedValue)) "(nulo)" else observedValue)
          })
      ),
      defaultSorted = list(MONTH = "desc", LINE_NUMBER = "asc"),
      searchable = TRUE,
      filterable = TRUE,
      highlight = TRUE,
      compact = TRUE,
      defaultPageSize = 10
    )

    tagList(
      div(class = "gi-page-head", h2(tableName),
        div(class = "gi-meta", "DI_LOAD_AUDIT, versão vigente de cada mês")),
      tableKpis,
      layout_columns(
      fill = FALSE,
        col_widths = c(5, 7),
        card(card_header("Violações por mês e tipo de restrição"), card_body(monthChart)),
        card(card_header("Restrições violadas"), card_body(constraintTable))
      ),
      card(
        card_header("Restrições violadas juntas na mesma linha", span(class = "gi-card-note",
          "UpSet: cada coluna é uma combinação exata; passe o mouse para destacar")),
        card_body(upsetChart)
      ),
      card(
        card_header("Amostra das linhas reprovadas", span(class = "gi-card-note", sprintf(
          "até %d linhas por evento, todo o histórico", pipelineConfig$report_audit_sample_lines
        ))),
        card_body(sampleTable)
      )
    )
  })
}
####
## Fim
#
