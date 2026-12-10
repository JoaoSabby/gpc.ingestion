CreateDashboardProfile <- function(profileHistory, tableNames, pipelineConfig){

  ## Rotulos e cores dos tipos de perfil, em ordem fixa
  kindLabels <- c(NUMERIC = "Numérico", DATE = "Data", TEXT = "Texto", BOOLEAN = "Lógico")
  detailLabels <- c(
    COLUMN_TYPE = "Tipo no banco", ROW_COUNT = "Linhas", QTD_NULL = "Nulos",
    QTD_DISTINCT = "Distintos", QTD_ZEROS = "Zeros", QTD_EMPTY = "Vazios",
    MIN_VALUE = "Mínimo", Q01_VALUE = "Q01", Q05_VALUE = "Q05", Q25_VALUE = "Q25",
    Q50_VALUE = "Mediana", Q75_VALUE = "Q75", Q95_VALUE = "Q95", Q99_VALUE = "Q99",
    MAX_VALUE = "Máximo", AVG_VALUE = "Média", STD_VALUE = "Desvio padrão",
    SKEWNESS_VALUE = "Assimetria", KURTOSIS_VALUE = "Curtose",
    TUKEY_LOWER_FENCE = "Cerca inferior (Tukey)", TUKEY_UPPER_FENCE = "Cerca superior (Tukey)",
    QTD_TRUE = "Verdadeiros", QTD_FALSE = "Falsos", TRUE_PERCENTAGE = "% verdadeiro",
    MIN_LENGTH = "Menor tamanho", MAX_LENGTH = "Maior tamanho", AVG_LENGTH = "Tamanho médio",
    MODE_VALUE = "Moda", MODE_COUNT = "Frequência da moda", ENTROPY = "Entropia (bits)"
  )

  ## Numeros guardados como texto no perfil viram valores com casas decimais
  numericText <- c("AVG_VALUE", "STD_VALUE", "SKEWNESS_VALUE", "KURTOSIS_VALUE")
  profileHistory[numericText] <- lapply(profileHistory[numericText], function(textValue){
    numberValue <- suppressWarnings(as.numeric(textValue))
    ifelse(is.na(numberValue), textValue, FormatDashboardNumber(numberValue, 4L))
  })

  CreateDashboardTablePanels(tableNames, function(tableName){
    tableProfile <- profileHistory[profileHistory$TABLE_NAME == tableName, , drop = FALSE]
    if(nrow(tableProfile) == 0L){
      return(tagList(div(class = "gi-page-head", h2(tableName)),
        card(card_body(div(class = "gi-empty", sprintf(
          "Sem perfil nos últimos %d meses.", pipelineConfig$report_profile_months
        ))))))
    }
    profileMonths <- sort(unique(tableProfile$DATA_REFERENCIA), decreasing = TRUE)
    lastProfile <- tableProfile[tableProfile$DATA_REFERENCIA == profileMonths[1], , drop = FALSE]
    profileId <- sprintf("gi-profile-%d", match(tableName, tableNames))

    ## Indicadores do ultimo mes; coluna vazia so conta com linhas no lote
    isEmptyColumn <- lastProfile$ROW_COUNT > 0 & lastProfile$QTD_NULL == lastProfile$ROW_COUNT
    tableKpis <- div(
      class = "gi-kpis",
      CreateDashboardKpi("Colunas", nrow(lastProfile), substr(profileMonths[1], 1, 7), "neutral"),
      CreateDashboardKpi("Linhas", FormatDashboardNumber(max(lastProfile$ROW_COUNT)),
        kpiStatus = "neutral"),
      CreateDashboardKpi("Colunas com nulos", sum(lastProfile$QTD_NULL > 0),
        kpiStatus = if(any(lastProfile$QTD_NULL > 0)) "warning" else "good"),
      CreateDashboardKpi("Colunas vazias", sum(isEmptyColumn), "100% nulas",
        if(any(isEmptyColumn)) "critical" else "good"),
      CreateDashboardKpi("Categóricas", sum(lastProfile$IS_ENUM == "Y"), "enums", "neutral")
    )

    ## Percentual de nulos por coluna no ultimo mes
    nullChart <- lastProfile[order(lastProfile$NULL_PERCENTAGE), , drop = FALSE] |>
      e_charts(COLUMN_NAME, height = sprintf("%dpx", max(220, 26 * nrow(lastProfile) + 60)),
        width = "100%") |>
      e_bar(NULL_PERCENTAGE, name = "% nulos", itemStyle = list(borderRadius = c(0, 4, 4, 0))) |>
      e_flip_coords() |>
      e_color(pipelineConfig$report_palette[1]) |>
      e_x_axis(max = 100) |>
      e_tooltip(trigger = "axis") |>
      e_legend(show = FALSE) |>
      e_grid(left = 8, right = 24, top = 8, bottom = 24, containLabel = TRUE)

    ## Perfil de todos os meses; o seletor de mes filtra a tabela
    profileColumns <- c(
      "COLUMN_NAME", "PROFILE_KIND", "IS_ENUM", "NULL_PERCENTAGE", "QTD_DISTINCT", "MIN_VALUE",
      "Q50_VALUE", "MAX_VALUE", "AVG_VALUE", "STD_VALUE", "DATA_REFERENCIA"
    )
    profileTable <- reactable(
      tableProfile[profileColumns],
      columns = list(
        COLUMN_NAME = colDef(name = "Coluna", minWidth = 150,
          cell = function(columnName) span(class = "gi-mono", columnName)),
        PROFILE_KIND = colDef(name = "Perfil", width = 95,
          cell = function(profileKind) kindLabels[[profileKind]]),
        IS_ENUM = colDef(name = "Enum", width = 70, align = "center",
          cell = function(isEnum) if(isEnum == "Y") "Sim" else ""),
        NULL_PERCENTAGE = colDef(name = "% nulos", minWidth = 140,
          cell = function(nullPercentage){
            CreateDashboardBarCell(nullPercentage, 100,
              if(is.na(nullPercentage)) "\u2014" else
                paste0(FormatDashboardNumber(nullPercentage, 1L), "%"),
              if(isTRUE(nullPercentage >= 50)) "critical")
          }),
        QTD_DISTINCT = colDef(name = "Distintos", width = 95, align = "right",
          cell = function(distinctCount) FormatDashboardNumber(distinctCount)),
        MIN_VALUE = colDef(name = "Mínimo", minWidth = 110,
          cell = function(profileValue) if(is.na(profileValue)) "\u2014" else profileValue),
        Q50_VALUE = colDef(name = "Mediana", minWidth = 100,
          cell = function(profileValue) if(is.na(profileValue)) "\u2014" else profileValue),
        MAX_VALUE = colDef(name = "Máximo", minWidth = 110,
          cell = function(profileValue) if(is.na(profileValue)) "\u2014" else profileValue),
        AVG_VALUE = colDef(name = "Média", minWidth = 100,
          cell = function(profileValue) if(is.na(profileValue)) "\u2014" else profileValue),
        STD_VALUE = colDef(name = "Desvio", minWidth = 100,
          cell = function(profileValue) if(is.na(profileValue)) "\u2014" else profileValue),
        DATA_REFERENCIA = colDef(show = FALSE, filterable = TRUE)
      ),
      defaultSorted = list(DATA_REFERENCIA = "desc"),
      details = function(rowIndex){
        profileRow <- tableProfile[rowIndex, , drop = FALSE]
        detailValues <- vapply(names(detailLabels), function(fieldName){
          fieldValue <- profileRow[[fieldName]]
          if(is.numeric(fieldValue)){
            FormatDashboardNumber(fieldValue, if(isTRUE(fieldValue %% 1 == 0)) 0L else 2L)
          } else {
            ifelse(is.na(fieldValue), "\u2014", as.character(fieldValue))
          }
        }, character(1))
        isShown <- detailValues != "\u2014"
        categoryJson <- if(is.na(profileRow$CATEGORY_VALUES)) profileRow$TOP_VALUES else
          profileRow$CATEGORY_VALUES
        categoryValues <- if(is.na(categoryJson)) NULL else head(fromJSON(categoryJson), 20L)
        div(
          class = "gi-detail",
          tags$dl(lapply(unname(which(isShown)), function(fieldIndex){
            div(tags$dt(detailLabels[[fieldIndex]]), tags$dd(detailValues[[fieldIndex]]))
          })),
          if(length(categoryValues) > 0L){
            tagList(
              h6(if(is.na(profileRow$CATEGORY_VALUES)) "Valores mais frequentes" else
                "Distribuição das categorias"),
              lapply(seq_len(nrow(categoryValues)), function(valueIndex){
                CreateDashboardBarCell(
                  categoryValues$pct[valueIndex], max(categoryValues$pct),
                  sprintf("%s · %s (%s%%)", categoryValues$value[valueIndex],
                    FormatDashboardNumber(categoryValues$count[valueIndex]),
                    FormatDashboardNumber(categoryValues$pct[valueIndex], 1L))
                )
              })
            )
          }
        )
      },
      highlight = TRUE,
      compact = TRUE,
      defaultPageSize = 25,
      elementId = profileId
    )

    tagList(
      div(class = "gi-page-head", h2(tableName),
        div(class = "gi-meta", "DI_LOAD_PROFILE, uma linha por coluna e mês")),
      tableKpis,
      layout_columns(
      fill = FALSE,
        col_widths = c(4, 8),
        card(card_header("% de nulos por coluna", span(class = "gi-card-note",
          substr(profileMonths[1], 1, 7))), card_body(nullChart)),
        card(
          card_header(
            "Perfil das colunas",
            span(class = "gi-card-note", "clique na linha para quantis e categorias")
          ),
          card_body(
            div(class = "gi-month-picker", tags$label("Mês", `for` = paste0(profileId, "-month")),
              tags$select(
                id = paste0(profileId, "-month"),
                class = "form-select form-select-sm gi-month-select",
                `data-target` = profileId,
                lapply(profileMonths, function(profileMonth){
                  tags$option(value = profileMonth, substr(profileMonth, 1, 7))
                })
              )),
            profileTable
          )
        )
      )
    )
  })
}
####
## Fim
#
