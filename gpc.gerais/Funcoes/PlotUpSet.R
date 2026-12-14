#' @title Desenhar um gráfico UpSet das combinações de conjuntos
#'
#' @usage
#' PlotUpSet(
#'   dataMembership,
#'   countColumn = NULL,
#'   countLabel = "Linhas",
#'   title = NULL,
#'   maxIntersections = 40L,
#'   dirAssets = "gpc.gerais/Recursos/upset"
#' )
#'
#' @description
#' Monta um gráfico UpSet, autocontido em HTML, com a quantidade de linhas (ou a soma
#' de uma coluna de peso) em cada combinação de conjuntos, a partir de uma tabela de
#' pertinência com uma coluna lógica por conjunto.
#'
#' @details
#' Os argumentos são validados na entrada: a pertinência deve ser tabela com colunas
#' lógicas ou 0/1 sem ausentes e nomes únicos, a coluna de peso deve existir, o limite
#' de combinações deve ser inteiro positivo e os arquivos do gráfico devem estar em
#' \code{dirAssets}. As linhas são agregadas por combinação; as linhas fora de todos os
#' conjuntos são separadas. As combinações são ordenadas pelo total e limitadas a
#' \code{maxIntersections}. A especificação vai em JSON, e bibliotecas, estilo e
#' chamada de desenho são embutidos no próprio HTML.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(PlotUpSet, code = FALSE), "PlotUpSet")`
#'
#' @param dataMembership \code{tibble} de pertinência, com uma coluna lógica (ou 0/1)
#'   por conjunto.
#' @param countColumn Texto com o nome da coluna de peso, ou \code{NULL} (padrão) para
#'   contar linhas.
#' @param countLabel Texto do rótulo da contagem (padrão \code{"Linhas"}).
#' @param title Texto do título do gráfico, ou \code{NULL} (padrão) sem título.
#' @param maxIntersections Inteiro com o máximo de combinações exibidas (padrão
#'   \code{40L}).
#' @param dirAssets Texto com a pasta dos arquivos JavaScript e CSS do gráfico.
#'
#' @return Objeto \code{browsable} do \code{htmltools} (\code{tagList}) com o gráfico.
#'
#' @seealso \code{\link{CreateDashboardAudit}}, \code{\link{SaveHtmlStandalone}}
#'
#' @references
#' Lex, A.; Gehlenborg, N.; Strobelt, H.; Vuillemot, R.; Pfister, H. (2014). UpSet:
#' Visualization of Intersecting Sets. IEEE Transactions on Visualization and Computer
#' Graphics, 20(12), 1983-1992. \url{https://doi.org/10.1109/TVCG.2014.2346248}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' upsetPlot <- PlotUpSet(
#'   dataMembership = auditCombinations,
#'   countColumn = "ROW_COUNT",
#'   title = "Restrições violadas"
#' )
#' }
#'
#' @export
PlotUpSet <- function(
  dataMembership,
  countColumn = NULL,
  countLabel = "Linhas",
  title = NULL,
  maxIntersections = 40L,
  dirAssets = "gpc.gerais/Recursos/upset"
){

  ## Valida os argumentos

  # Pertinencia informada como tabela com colunas
  isMembershipTable <- is.data.frame(dataMembership) && ncol(dataMembership) > 0L

  # Interrompe quando a pertinencia nao e uma tabela com colunas
  if(!isMembershipTable){
    cli_abort("{.arg dataMembership} deve ser uma tabela com colunas.", call = caller_env())
  }

  # Coluna de peso ausente ou existente na tabela
  isValidCount <- is.null(countColumn) ||
    (is_string(countColumn) && countColumn %in% names(dataMembership))

  # Interrompe quando a coluna de peso nao existe
  if(!isValidCount){
    cli_abort(
      "{.arg countColumn} deve ser o nome de uma coluna de {.arg dataMembership}.",
      call = caller_env()
    )
  }

  # Rotulo e titulo como textos
  isValidText <- is_string(countLabel) && (is.null(title) || is_string(title))

  # Interrompe quando o rotulo ou o titulo nao e texto
  if(!isValidText){
    cli_abort(
      "{.arg countLabel} e {.arg title} devem ser textos de comprimento 1.",
      call = caller_env()
    )
  }

  # Limite de combinacoes inteiro e positivo
  isIntersectionLimit <- is_scalar_integerish(maxIntersections) && maxIntersections >= 1L

  # Interrompe quando o limite de combinacoes nao e inteiro positivo
  if(!isIntersectionLimit){
    cli_abort("{.arg maxIntersections} deve ser um inteiro positivo.", call = caller_env())
  }

  # Arquivos do grafico
  assetFiles <- file.path(dirAssets, c("d3.min.js", "plot.umd.min.js", "upset.js", "upset.css"))

  # Arquivos ausentes
  missingAssets <- assetFiles[!file.exists(assetFiles)]

  # Interrompe quando falta algum arquivo
  if(length(missingAssets) > 0L){
    cli_abort("Arquivos do gráfico ausentes: {.path {missingAssets}}.", call = caller_env())
  }

  ## Valida as colunas de pertinencia e os pesos

  # Colunas de conjuntos: todas menos a de peso
  setColumns <- setdiff(names(dataMembership), countColumn)

  # Coluna logica ou 0/1, sem NA
  isMembership <- map_lgl(
    .x = dataMembership[setColumns],
    .f = function(setValues){

      # Coluna logica ou numerica so com 0 e 1
      isFlag <- is.logical(setValues) || (is.numeric(setValues) && all(setValues %in% c(0, 1)))

      # Coluna de pertinencia nao tem ausentes
      isMembershipColumn <- isFlag && !anyNA(setValues)

      # Retorna se a coluna e de pertinencia
      return(isMembershipColumn)
    }
  )

  # Colunas invalidas
  invalidColumns <- setColumns[!isMembership]

  # Conjuntos presentes, validos e com nomes unicos
  isValidSets <- length(setColumns) > 0L &&
    length(invalidColumns) == 0L &&
    anyDuplicated(setColumns) == 0L

  # Interrompe quando as colunas de conjuntos sao invalidas
  if(!isValidSets){
    cli_abort(
      "Conjuntos inválidos (nome único, lógico ou 0/1, sem NA): {.field {invalidColumns}}.",
      call = caller_env()
    )
  }

  # Peso de cada linha; sem coluna de peso, cada linha vale 1
  rowWeights <- rep(1, nrow(dataMembership))

  # Com coluna de peso, usa o peso informado
  if(!is.null(countColumn)){
    rowWeights <- dataMembership[[countColumn]]
  }

  # Pesos numericos, sem NA e nao negativos
  isValidWeight <- is.numeric(rowWeights) && !anyNA(rowWeights) && all(rowWeights >= 0)

  # Interrompe quando os pesos sao invalidos
  if(!isValidWeight){
    cli_abort(
      "{.arg countColumn} deve ser numérica, sem NA e sem valores negativos.",
      call = caller_env()
    )
  }

  ## Agrega as linhas por combinacao de conjuntos

  # Chave de cada linha: um digito 0/1 por conjunto
  membershipFlags <- map(
    .x = dataMembership[setColumns],
    .f = function(setValues) fifelse(as.logical(setValues), "1", "0")
  )

  # Junta os digitos de cada linha na chave
  membershipKeys <- exec(paste0, !!!unname(membershipFlags))

  # Peso de cada combinacao com peso positivo
  combinations <- tibble(COMBINATION_KEY = membershipKeys, ROW_WEIGHT = rowWeights) |>
    group_by(COMBINATION_KEY) |>
    summarise(COMBINATION_COUNT = sum(ROW_WEIGHT), .groups = "drop") |>
    filter(COMBINATION_COUNT > 0)

  # Conjuntos de cada combinacao e grau
  combinationSets <- map(
    .x = str_split(combinations$COMBINATION_KEY, ""),
    .f = function(setFlags) setColumns[setFlags == "1"]
  )

  # Grau de cada combinacao
  combinations$DEGREE <- lengths(combinationSets)

  ## Separa as linhas fora de todos os conjuntos

  # Combinacao sem nenhum conjunto
  isNone <- combinations$DEGREE == 0L

  # Peso das linhas fora de todos os conjuntos
  noneTotal <- sum(combinations$COMBINATION_COUNT[isNone])

  # Conjuntos das combinacoes com algum conjunto
  combinationSets <- combinationSets[!isNone]

  # Mantem so as combinacoes com algum conjunto
  combinations <- combinations[!isNone, ]

  # Sem combinacao, mensagem no lugar do grafico
  if(nrow(combinations) == 0L){

    # Monta a mensagem de grafico sem combinacao
    emptyPlot <- browsable(div(class = "upset-empty", "Sem combinações para exibir."))

    # Retorna a mensagem
    return(emptyPlot)
  }

  ## Ordena as combinacoes e limita as exibidas

  # Ordem: maior peso e menor grau primeiro
  combinationOrder <- order(-combinations$COMBINATION_COUNT, combinations$DEGREE)

  # Combinacoes exibidas
  shownIndex <- head(combinationOrder, maxIntersections)

  # Combinacoes omitidas
  omittedIndex <- setdiff(combinationOrder, shownIndex)

  # Peso total de cada conjunto
  setSizes <- map_dbl(
    .x = setColumns,
    .f = function(setName){

      # Combinacoes que contem o conjunto
      hasSet <- map_lgl(.x = combinationSets, .f = function(lineSet) setName %in% lineSet)

      # Soma o peso das combinacoes com o conjunto
      setTotal <- sum(combinations$COMBINATION_COUNT[hasSet])

      # Retorna o peso do conjunto
      return(setTotal)
    }
  )

  # Ordem dos conjuntos: maior peso primeiro, depois nome
  setOrder <- order(-setSizes, setColumns)

  ## Monta a especificacao lida pelo script do grafico

  # Especificacao
  plotSpec <- list(
    title = title,
    countLabel = countLabel,
    total = sum(rowWeights),
    noneTotal = noneTotal,
    intersectionCount = nrow(combinations),
    omittedCount = length(omittedIndex),
    omittedTotal = sum(combinations$COMBINATION_COUNT[omittedIndex]),
    sets = map(
      .x = setOrder,
      .f = function(setIndex) list(name = setColumns[[setIndex]], size = setSizes[[setIndex]])
    ),
    intersections = map(
      .x = shownIndex,
      .f = function(combinationIndex){
        list(
          key = combinations$COMBINATION_KEY[[combinationIndex]],
          sets = I(combinationSets[[combinationIndex]]),
          degree = combinations$DEGREE[[combinationIndex]],
          count = combinations$COMBINATION_COUNT[[combinationIndex]]
        )
      }
    )
  )

  # Especificacao em JSON, sem fechamento de tag literal
  specJson <- toJSON(plotSpec, auto_unbox = TRUE, digits = NA, null = "null") |>
    str_replace_all(fixed("</"), "<\\\\/")

  ## Embute bibliotecas, estilo e chamada de desenho no proprio HTML

  # Texto de cada arquivo do grafico
  assetText <- map_chr(
    .x = assetFiles,
    .f = function(assetFile){
      str_flatten(readLines(assetFile, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
    }
  )

  # Grafico com estilo, bibliotecas e chamada de desenho
  upsetPlot <- browsable(tagList(
    singleton(tags$style(HTML(assetText[[4L]]))),
    singleton(tags$script(HTML(str_flatten(assetText[1:3], collapse = "\n;\n")))),
    div(class = "upset"),
    tags$script(HTML(paste0(
      "GpcUpSet.render(document.currentScript.previousElementSibling, ", specJson, ");"
    )))
  ))

  # Retorna o grafico UpSet
  return(upsetPlot)
}
####
## Fim
#
