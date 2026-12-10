ServePipelineMonitor <- function(monitorPlan, visualHost, visualPort){

  ## Responde a pagina na raiz e a situacao atual em /status
  runServer(visualHost, visualPort, list(call = function(httpRequest){
    if(!identical(httpRequest$PATH_INFO, "/status")){
      return(list(
        status = 200L,
        headers = list("Content-Type" = "text/html; charset=utf-8"),
        body = monitorPlan$monitorPage
      ))
    }
    list(
      status = 200L,
      headers = list("Content-Type" = "application/json", "Cache-Control" = "no-store"),
      body = toJSON(
        c(monitorPlan$monitorHeader, ReadPipelineProgress(monitorPlan)),
        auto_unbox = TRUE, dataframe = "rows", digits = NA
      )
    )
  }))
}
####
## Fim
#
