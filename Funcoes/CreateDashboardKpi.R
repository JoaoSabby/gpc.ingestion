CreateDashboardKpi <- function(kpiLabel, kpiValue, kpiNote = NULL, kpiStatus = NULL){

  ## Indicador com rotulo, valor e nota; o status colore so a borda superior
  div(
    class = paste(c("gi-kpi", if(!is.null(kpiStatus)) paste0("is-", kpiStatus)), collapse = " "),
    div(class = "gi-kpi-label", kpiLabel),
    div(class = "gi-kpi-value", kpiValue),
    if(!is.null(kpiNote)) div(class = "gi-kpi-note", kpiNote)
  )
}
####
## Fim
#
