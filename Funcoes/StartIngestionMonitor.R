StartIngestionMonitor <- function(loadUnits, monitorTitle, pipelineConfig){

  ## Modo visual desligado: nenhum painel
  if(!pipelineConfig$visual_mode){
    return(NULL)
  }

  ## Uma unidade por tabela e mes; o store de cada evento fica na pasta do mes
  referenceDates <- as.Date(loadUnits$DATA_REFERENCIA)
  StartPipelineMonitor(
    monitorUnits = data.frame(
      UNIT_LABEL = loadUnits$TABLE_CODE,
      UNIT_DETAIL = format(referenceDates, "%Y-%m"),
      STORE_GLOB = file.path(
        pipelineConfig$path_store, loadUnits$TABLE_CODE, format(referenceDates, "%Y%m"), "*",
        "_targets"
      )
    ),
    monitorTitle = monitorTitle,
    unitTitle = "Tabelas",
    visualHost = pipelineConfig$visual_host,
    visualPort = pipelineConfig$visual_port
  )
}
####
## Fim
#
