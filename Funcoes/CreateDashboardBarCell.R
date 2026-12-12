CreateDashboardBarCell <- function(cellValue, maxValue, cellLabel, barStatus = NULL){

  ## Calcula a largura da barra, proporcional ao maior valor da coluna

  # Valor e maximo validos para a proporcao
  hasProportion <- !is.na(cellValue) && !is.na(maxValue) && maxValue > 0

  # Sem proporcao valida, a barra fica vazia
  barWidth <- 0

  # Com proporcao valida, calcula a largura
  if(hasProportion){
    barWidth <- round(100 * cellValue / maxValue, 1L)
  }

  ## Monta a classe da barra, com o status quando informado
  barClass <- "gi-bar-fill"

  # Com status informado, acrescenta a classe do status
  if(!is.null(barStatus)){
    barClass <- paste0("gi-bar-fill is-", barStatus)
  }

  ## Monta a barra horizontal com o rotulo ao lado
  barCell <- div(
    class = "gi-bar-cell",
    div(
      class = "gi-bar-track",
      div(
        class = barClass,
        style = paste0("width: ", barWidth, "%")
      )
    ),
    span(class = "gi-bar-label", cellLabel)
  )

  # Retorna a celula com a barra
  return(barCell)
}
####
## Fim
#
