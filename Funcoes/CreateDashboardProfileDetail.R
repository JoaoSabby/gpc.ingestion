CreateDashboardProfileDetail <- function(profileRow, detailLabels){

  ## Formata cada campo do detalhe

  # Texto de cada campo; numero inteiro sem casas, decimal com duas, ausente vira travessao
  detailValues <- map_chr(
    .x = names(detailLabels),
    .f = function(fieldName){

      # Valor do campo na linha
      fieldValue <- profileRow[[fieldName]]

      # Texto padrao do campo
      fieldText <- fcoalesce(as.character(fieldValue), "—")

      # Numero formatado; inteiro sem casas decimais
      if(is.numeric(fieldValue)){
        decimalDigits <- 2L
        if(isTRUE(fieldValue %% 1 == 0)){
          decimalDigits <- 0L
        }
        fieldText <- FormatDashboardNumber(numberValue = fieldValue, decimalDigits = decimalDigits)
      }

      # Retorna o texto do campo
      return(fieldText)
    }
  )

  # Somente os campos preenchidos
  isShown <- detailValues != "—"

  ## Le as categorias ou os valores mais frequentes guardados em JSON

  # Categorias da coluna enum; sem elas, os valores mais frequentes
  hasCategories <- !is.na(profileRow$CATEGORY_VALUES)

  # JSON padrao: valores mais frequentes
  categoryJson <- profileRow$TOP_VALUES

  # Titulo padrao: valores mais frequentes
  categoryTitle <- "Valores mais frequentes"

  # Coluna enum usa as categorias
  if(hasCategories){
    categoryJson <- profileRow$CATEGORY_VALUES
    categoryTitle <- "Distribuição das categorias"
  }

  # Ate 20 valores; sem JSON, nenhum
  categoryValues <- tibble()

  # Com JSON, le ate 20 valores
  if(!is.na(categoryJson)){
    categoryValues <- head(as_tibble(fromJSON(categoryJson)), 20L)
  }

  ## Monta as barras dos valores
  categoryBars <- NULL

  # Com valores, monta as barras
  if(nrow(categoryValues) > 0L){
    categoryBars <- tagList(
      h6(categoryTitle),
      pmap(
        .l = list(categoryValues$value, categoryValues$count, categoryValues$pct),
        .f = function(categoryValue, categoryCount, categoryPct){
          CreateDashboardBarCell(
            cellValue = categoryPct,
            maxValue  = max(categoryValues$pct),
            cellLabel = paste0(
              categoryValue, " · ",
              FormatDashboardNumber(categoryCount), " (",
              FormatDashboardNumber(numberValue = categoryPct, decimalDigits = 1L), "%)"
            )
          )
        }
      )
    )
  }

  ## Monta o detalhe com os campos e as barras
  profileDetail <- div(
    class = "gi-detail",
    tags$dl(map2(
      .x = detailLabels[isShown],
      .y = detailValues[isShown],
      .f = function(fieldLabel, fieldText) div(tags$dt(fieldLabel), tags$dd(fieldText))
    )),
    categoryBars
  )

  # Retorna o detalhe da coluna
  return(profileDetail)
}
####
## Fim
#
