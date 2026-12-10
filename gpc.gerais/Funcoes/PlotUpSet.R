PlotUpSet <- function(
  dataMembership,
  countColumn = NULL,
  countLabel = "Linhas",
  title = NULL,
  maxIntersections = 40L,
  dirAssets = "gpc.gerais/Recursos/upset"
){

  ## Valida os argumentos
  if(!is.data.frame(dataMembership) || ncol(dataMembership) == 0L){
    cli_abort("{.arg dataMembership} deve ser um data frame com colunas.", call = caller_env())
  }
  if(!is.null(countColumn) && !(is_string(countColumn) && countColumn %in% names(dataMembership))){
    cli_abort("{.arg countColumn} deve ser o nome de uma coluna de {.arg dataMembership}.",
      call = caller_env())
  }
  if(!is_string(countLabel) || !(is.null(title) || is_string(title))){
    cli_abort("{.arg countLabel} e {.arg title} devem ser textos de comprimento 1.",
      call = caller_env())
  }
  if(!is_scalar_integerish(maxIntersections) || maxIntersections < 1L){
    cli_abort("{.arg maxIntersections} deve ser um inteiro positivo.", call = caller_env())
  }
  assetFiles <- file.path(dirAssets, c("d3.min.js", "plot.umd.min.js", "upset.js", "upset.css"))
  if(!all(file.exists(assetFiles))){
    cli_abort("Arquivos do grafico ausentes: {.path {assetFiles[!file.exists(assetFiles)]}}.",
      call = caller_env())
  }

  ## Valida as colunas de pertinencia e os pesos
  setColumns <- setdiff(names(dataMembership), countColumn)
  isMembership <- vapply(dataMembership[setColumns], function(setValues){
    (is.logical(setValues) || (is.numeric(setValues) && all(setValues %in% c(0, 1)))) &&
      !anyNA(setValues)
  }, logical(1))
  if(length(setColumns) == 0L || !all(isMembership) || anyDuplicated(setColumns) > 0L){
    cli_abort(c(
      "As colunas de conjuntos devem ter nomes unicos e valores logicos ou 0/1, sem NA.",
      x = "Colunas invalidas: {.field {setColumns[!isMembership]}}."
    ), call = caller_env())
  }
  rowWeights <- if(is.null(countColumn)) rep(1, nrow(dataMembership)) else
    dataMembership[[countColumn]]
  if(!is.numeric(rowWeights) || anyNA(rowWeights) || any(rowWeights < 0)){
    cli_abort("{.arg countColumn} deve ser numerica, sem NA e sem valores negativos.",
      call = caller_env())
  }

  ## Agrega as linhas por combinacao de conjuntos
  membershipKeys <- do.call(paste0, lapply(dataMembership[setColumns], function(setValues){
    ifelse(as.logical(setValues), "1", "0")
  }))
  if(length(membershipKeys) == 0L) membershipKeys <- character()
  combinationCounts <- rowsum(rowWeights, membershipKeys, reorder = FALSE)[, 1]
  combinationCounts <- combinationCounts[combinationCounts > 0]
  combinationFlags <- strsplit(names(combinationCounts), "", fixed = TRUE)
  combinationSets <- lapply(combinationFlags, function(setFlags) setColumns[setFlags == "1"])
  combinationDegree <- lengths(combinationSets)

  ## Separa as linhas fora de todos os conjuntos
  isNone <- combinationDegree == 0L
  noneTotal <- sum(combinationCounts[isNone])
  combinationCounts <- combinationCounts[!isNone]
  combinationSets <- combinationSets[!isNone]
  combinationDegree <- combinationDegree[!isNone]
  if(length(combinationCounts) == 0L){
    return(browsable(div(class = "upset-empty", "Sem combinações para exibir.")))
  }

  ## Ordena as combinacoes e limita as exibidas
  combinationOrder <- order(-combinationCounts, combinationDegree)
  shownIndex <- head(combinationOrder, maxIntersections)
  omittedIndex <- setdiff(combinationOrder, shownIndex)
  setSizes <- vapply(setColumns, function(setName){
    sum(combinationCounts[vapply(combinationSets, function(s) setName %in% s, logical(1))])
  }, numeric(1))
  setOrder <- order(-setSizes, setColumns)

  ## Monta a especificacao lida pelo script do grafico
  plotSpec <- list(
    title = title,
    countLabel = countLabel,
    total = sum(rowWeights),
    noneTotal = noneTotal,
    intersectionCount = length(combinationCounts),
    omittedCount = length(omittedIndex),
    omittedTotal = sum(combinationCounts[omittedIndex]),
    sets = lapply(setOrder, function(k) list(name = setColumns[k], size = setSizes[[k]])),
    intersections = lapply(shownIndex, function(k) list(
      key = names(combinationCounts)[k],
      sets = I(combinationSets[[k]]),
      degree = combinationDegree[k],
      count = combinationCounts[[k]]
    ))
  )
  specJson <- toJSON(plotSpec, auto_unbox = TRUE, digits = NA, null = "null")
  specJson <- gsub("</", "<\\/", specJson, fixed = TRUE)

  ## Embute bibliotecas, estilo e chamada de desenho no proprio HTML
  assetText <- vapply(assetFiles, function(assetFile){
    paste(readLines(assetFile, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
  }, character(1))
  browsable(tagList(
    singleton(tags$style(HTML(assetText[[4]]))),
    singleton(tags$script(HTML(paste(assetText[1:3], collapse = "\n;\n")))),
    div(class = "upset"),
    tags$script(HTML(sprintf(
      "GpcUpSet.render(document.currentScript.previousElementSibling, %s);", specJson
    )))
  ))
}
####
## Fim
#
