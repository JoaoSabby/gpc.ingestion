CreateDashboardBarCell <- function(cellValue, maxValue, cellLabel, barStatus = NULL){

  ## Barra horizontal proporcional ao maior valor da coluna, com o rotulo ao lado
  barWidth <- if(is.na(cellValue) || is.na(maxValue) || maxValue <= 0){
    0
  } else {
    100 * cellValue / maxValue
  }
  div(
    class = "gi-bar-cell",
    div(
      class = "gi-bar-track",
      div(
        class = paste(c("gi-bar-fill", if(!is.null(barStatus)) paste0("is-", barStatus)),
          collapse = " "),
        style = sprintf("width: %.1f%%", barWidth)
      )
    ),
    span(class = "gi-bar-label", cellLabel)
  )
}
####
## Fim
#
