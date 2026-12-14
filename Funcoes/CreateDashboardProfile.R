#' @title Montar a aba de perfil das colunas do painel
#'
#' @usage
#' CreateDashboardProfile(profileHistory, tableNames)
#'
#' @description
#' Monta a aba do painel com o perfil das colunas de cada tabela nos últimos meses, com
#' o detalhe de cada coluna.
#'
#' @details
#' Os números guardados como texto no perfil são exibidos com quatro casas decimais.
#' Tabela sem perfil mostra um painel informativo.
#'
#' O painel é de acompanhamento e, por ora, não é chamado pela IngestCurrent.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(CreateDashboardProfile, code = FALSE), "CreateDashboardProfile")`
#'
#' @param profileHistory \code{tibble} do perfil das colunas, lido por
#'   \code{\link{ReadIngestionHistory}}.
#' @param tableNames Vetor de caracteres com os nomes das tabelas, na ordem do seletor.
#'
#' @return Objeto \code{htmltools} com o conteúdo da aba.
#'
#' @seealso \code{\link{CreateDashboardProfileDetail}}, \code{\link{PublishProfile}}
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
#' profileTab <- CreateDashboardProfile(
#'   profileHistory = profileHistory,
#'   tableNames = tableNames
#' )
#' }
#'
#' @export
CreateDashboardProfile <- function(profileHistory, tableNames){

  ## Define os rotulos exibidos

  # Rotulo de cada tipo de perfil
  kindLabels <- c(NUMERIC = "Numérico", DATE = "Data", TEXT = "Texto", BOOLEAN = "Lógico")

  # Rotulo de cada campo do detalhe da coluna, na ordem exibida
  detailLabels <- c(
    COLUMN_TYPE       = "Tipo no banco",
    ROW_COUNT         = "Linhas",
    QTD_NULL          = "Nulos",
    QTD_DISTINCT      = "Distintos",
    QTD_ZEROS         = "Zeros",
    QTD_EMPTY         = "Vazios",
    MIN_VALUE         = "Mínimo",
    Q01_VALUE         = "Q01",
    Q05_VALUE         = "Q05",
    Q25_VALUE         = "Q25",
    Q50_VALUE         = "Mediana",
    Q75_VALUE         = "Q75",
    Q95_VALUE         = "Q95",
    Q99_VALUE         = "Q99",
    MAX_VALUE         = "Máximo",
    AVG_VALUE         = "Média",
    STD_VALUE         = "Desvio padrão",
    SKEWNESS_VALUE    = "Assimetria",
    KURTOSIS_VALUE    = "Curtose",
    TUKEY_LOWER_FENCE = "Cerca inferior (Tukey)",
    TUKEY_UPPER_FENCE = "Cerca superior (Tukey)",
    QTD_TRUE          = "Verdadeiros",
    QTD_FALSE         = "Falsos",
    TRUE_PERCENTAGE   = "% verdadeiro",
    MIN_LENGTH        = "Menor tamanho",
    MAX_LENGTH        = "Maior tamanho",
    AVG_LENGTH        = "Tamanho médio",
    MODE_VALUE        = "Moda",
    MODE_COUNT        = "Frequência da moda",
    ENTROPY           = "Entropia (bits)"
  )

  ## Formata os numeros guardados como texto no perfil com quatro casas decimais
  profileHistory <- profileHistory |>
    mutate(across(
      .cols = c(AVG_VALUE, STD_VALUE, SKEWNESS_VALUE, KURTOSIS_VALUE),
      .fns = function(textValue){

        # Texto no formato numerico; os demais ficam como estao
        isNumberText <- str_detect(textValue, "^-?[0-9]+([.][0-9]+)?([eE][-+]?[0-9]+)?$")

        # Texto ausente nao e numerico
        isNumberText <- fcoalesce(isNumberText, FALSE)

        # Converte so os textos numericos
        formattedValue <- textValue

        # Formata os textos numericos
        formattedValue[isNumberText] <- FormatDashboardNumber(
          numberValue   = as.numeric(textValue[isNumberText]),
          decimalDigits = 4L
        )

        # Retorna os valores formatados
        return(formattedValue)
      }
    ))

  ## Monta um bloco por tabela
  profileTab <- CreateDashboardTablePanels(
    tableNames = tableNames,
    createTablePanel = function(tableName){

      # Perfil da tabela em todos os meses exibidos
      tableProfile <- profileHistory |>
        filter(TABLE_NAME == tableName)

      # Sem perfil, so a mensagem
      if(nrow(tableProfile) == 0L){

        # Monta o cabecalho com a mensagem de tabela sem perfil
        emptyPanel <- tagList(
          div(class = "gi-page-head", h2(tableName)),
          card(card_body(div(
            class = "gi-empty",
            paste("Sem perfil nos últimos", ConfigGet("report_profile_months"), "meses.")
          )))
        )

        # Retorna o painel sem perfil
        return(emptyPanel)
      }

      # Meses do mais recente ao mais antigo e o perfil do ultimo
      profileMonths <- sort(unique(tableProfile$DATA_REFERENCIA), decreasing = TRUE)

      # Mes mais recente
      lastMonth <- profileMonths[[1L]]

      # Perfil do mes mais recente
      lastProfile <- tableProfile |>
        filter(DATA_REFERENCIA == lastMonth)

      # Identificador da tabela interativa, usado pelo seletor de mes
      profileId <- paste0("gi-profile-", match(tableName, tableNames))

      ## Calcula os indicadores do ultimo mes

      # Colunas com algum nulo
      nullColumnCount <- sum(lastProfile$QTD_NULL > 0)

      # Coluna vazia: so conta com linhas no lote
      isEmptyColumn <- lastProfile$ROW_COUNT > 0 & lastProfile$QTD_NULL == lastProfile$ROW_COUNT

      # Quantidade de colunas vazias
      emptyColumnCount <- sum(isEmptyColumn)

      # Cor das colunas com nulos: alerta quando houver alguma
      nullStatus <- "good"

      # Com coluna com nulos, a cor vira alerta
      if(nullColumnCount > 0L){
        nullStatus <- "warning"
      }

      # Cor das colunas vazias: critica quando houver alguma
      emptyStatus <- "good"

      # Com coluna vazia, a cor vira critica
      if(emptyColumnCount > 0L){
        emptyStatus <- "critical"
      }

      # Indicadores
      tableKpis <- div(
        class = "gi-kpis",
        CreateDashboardKpi(
          kpiLabel  = "Colunas",
          kpiValue  = nrow(lastProfile),
          kpiNote   = str_sub(lastMonth, 1L, 7L),
          kpiStatus = "neutral"
        ),
        CreateDashboardKpi(
          kpiLabel  = "Linhas",
          kpiValue  = FormatDashboardNumber(max(lastProfile$ROW_COUNT)),
          kpiStatus = "neutral"
        ),
        CreateDashboardKpi(
          kpiLabel  = "Colunas com nulos",
          kpiValue  = nullColumnCount,
          kpiStatus = nullStatus
        ),
        CreateDashboardKpi(
          kpiLabel  = "Colunas vazias",
          kpiValue  = emptyColumnCount,
          kpiNote   = "100% nulas",
          kpiStatus = emptyStatus
        ),
        CreateDashboardKpi(
          kpiLabel  = "Categóricas",
          kpiValue  = sum(lastProfile$IS_ENUM == "Y"),
          kpiNote   = "enums",
          kpiStatus = "neutral"
        )
      )

      ## Monta o grafico do percentual de nulos por coluna no ultimo mes

      # Altura proporcional a quantidade de colunas
      chartHeight <- paste0(max(220, 26 * nrow(lastProfile) + 60), "px")

      # Barras horizontais por coluna
      nullChart <- lastProfile |>
        arrange(NULL_PERCENTAGE) |>
        e_charts(COLUMN_NAME, height = chartHeight, width = "100%") |>
        e_bar(NULL_PERCENTAGE, name = "% nulos", itemStyle = list(borderRadius = c(0, 4, 4, 0))) |>
        e_flip_coords() |>
        e_color(ConfigGet("report_palette")[[1L]]) |>
        e_x_axis(max = 100) |>
        e_tooltip(trigger = "axis") |>
        e_legend(show = FALSE) |>
        e_grid(left = 8, right = 24, top = 8, bottom = 24, containLabel = TRUE)

      ## Monta a tabela do perfil de todos os meses; o seletor de mes filtra a tabela

      # Celula de texto do perfil; ausente vira travessao
      profileCell <- function(profileValue) fcoalesce(as.character(profileValue), "—")

      # Tabela do perfil
      profileTable <- reactable(
        data = tableProfile |>
          select(
            COLUMN_NAME, PROFILE_KIND, IS_ENUM, NULL_PERCENTAGE, QTD_DISTINCT, MIN_VALUE,
            Q50_VALUE, MAX_VALUE, AVG_VALUE, STD_VALUE, DATA_REFERENCIA
          ),
        columns = list(
          COLUMN_NAME = colDef(
            name = "Coluna",
            minWidth = 150,
            cell = function(columnName) span(class = "gi-mono", columnName)
          ),
          PROFILE_KIND = colDef(
            name = "Perfil",
            width = 95,
            cell = function(profileKind) kindLabels[[profileKind]]
          ),
          IS_ENUM = colDef(
            name = "Enum",
            width = 70,
            align = "center",
            cell = function(isEnum) fifelse(isEnum == "Y", "Sim", "")
          ),
          NULL_PERCENTAGE = colDef(
            name = "% nulos",
            minWidth = 140,
            cell = function(nullPercentage){

              # Rotulo do percentual; ausente vira travessao
              nullLabel <- "—"

              # Com percentual, monta o rotulo
              if(!is.na(nullPercentage)){
                nullLabel <- paste0(
                  FormatDashboardNumber(
                    numberValue   = nullPercentage,
                    decimalDigits = 1L
                  ),
                  "%"
                )
              }

              # Barra critica a partir de 50%
              nullStatus <- NULL

              # A partir de 50%, a barra fica critica
              if(isTRUE(nullPercentage >= 50)){
                nullStatus <- "critical"
              }

              # Monta a barra do percentual
              nullBar <- CreateDashboardBarCell(
                cellValue = nullPercentage,
                maxValue  = 100,
                cellLabel = nullLabel,
                barStatus = nullStatus
              )

              # Retorna a barra do percentual
              return(nullBar)
            }
          ),
          QTD_DISTINCT = colDef(
            name = "Distintos",
            width = 95,
            align = "right",
            cell = function(distinctCount) FormatDashboardNumber(distinctCount)
          ),
          MIN_VALUE = colDef(name = "Mínimo", minWidth = 110, cell = profileCell),
          Q50_VALUE = colDef(name = "Mediana", minWidth = 100, cell = profileCell),
          MAX_VALUE = colDef(name = "Máximo", minWidth = 110, cell = profileCell),
          AVG_VALUE = colDef(name = "Média", minWidth = 100, cell = profileCell),
          STD_VALUE = colDef(name = "Desvio", minWidth = 100, cell = profileCell),
          DATA_REFERENCIA = colDef(show = FALSE, filterable = TRUE)
        ),
        defaultSorted = list(DATA_REFERENCIA = "desc"),
        details = function(rowIndex){
          CreateDashboardProfileDetail(
            profileRow   = tableProfile[rowIndex, ],
            detailLabels = detailLabels
          )
        },
        highlight = TRUE,
        compact = TRUE,
        defaultPageSize = 25,
        elementId = profileId
      )

      # Seletor de mes da tabela do perfil
      monthPicker <- div(
        class = "gi-month-picker",
        tags$label("Mês", `for` = paste0(profileId, "-month")),
        tags$select(
          id = paste0(profileId, "-month"),
          class = "form-select form-select-sm gi-month-select",
          `data-target` = profileId,
          map(
            .x = profileMonths,
            .f = function(profileMonth){
              tags$option(value = profileMonth, str_sub(profileMonth, 1L, 7L))
            }
          )
        )
      )

      # Monta cabecalho, indicadores, grafico e tabela da tabela
      tablePanel <- tagList(
        div(
          class = "gi-page-head",
          h2(tableName),
          div(class = "gi-meta", "DI_LOAD_PROFILE, uma linha por coluna e mês")
        ),
        tableKpis,
        layout_columns(
          fill = FALSE,
          col_widths = c(4, 8),
          card(
            card_header(
              "% de nulos por coluna",
              span(class = "gi-card-note", str_sub(lastMonth, 1L, 7L))
            ),
            card_body(nullChart)
          ),
          card(
            card_header(
              "Perfil das colunas",
              span(class = "gi-card-note", "clique na linha para quantis e categorias")
            ),
            card_body(monthPicker, profileTable)
          )
        )
      )

      # Retorna o painel da tabela
      return(tablePanel)
    }
  )

  # Retorna a aba de perfil
  return(profileTab)
}
####
## Fim
#
