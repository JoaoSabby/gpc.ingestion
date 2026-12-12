CreateDashboardKpi <- function(kpiLabel, kpiValue, kpiNote = NULL, kpiStatus = NULL){

  ## Monta a classe do indicador; o status colore so a borda superior
  kpiClass <- "gi-kpi"
  if(!is.null(kpiStatus)){
    kpiClass <- paste0("gi-kpi is-", kpiStatus)
  }

  ## Monta a nota, quando informada
  kpiNoteTag <- NULL
  if(!is.null(kpiNote)){
    kpiNoteTag <- div(class = "gi-kpi-note", kpiNote)
  }

  ## Monta o indicador com rotulo, valor e nota
  kpiTag <- div(
    class = kpiClass,
    div(class = "gi-kpi-label", kpiLabel),
    div(class = "gi-kpi-value", kpiValue),
    kpiNoteTag
  )

  # Retorna o indicador
  return(kpiTag)
}
####
## Fim
#
