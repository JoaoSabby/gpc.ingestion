ServePipelineMonitor <- function(monitorPlan, visualHost, visualPort){

  ## Atende a pagina na raiz e a situacao atual em /status
  runServer(
    host = visualHost,
    port = visualPort,
    app  = list(
      call = function(httpRequest){

        # Requisicao da situacao atual
        isStatusRequest <- identical(httpRequest$PATH_INFO, "/status")

        # Qualquer outro caminho recebe a pagina
        if(!isStatusRequest){
          pageResponse <- list(
            status  = 200L,
            headers = list("Content-Type" = "text/html; charset=utf-8"),
            body    = monitorPlan$monitorPage
          )
          return(pageResponse)
        }

        # Situacao atual em JSON, sem cache
        statusResponse <- list(
          status  = 200L,
          headers = list("Content-Type" = "application/json", "Cache-Control" = "no-store"),
          body    = toJSON(
            x          = c(monitorPlan$monitorHeader, ReadPipelineProgress(monitorPlan)),
            auto_unbox = TRUE,
            dataframe  = "rows",
            digits     = NA
          )
        )

        # Retorna a resposta da situacao
        return(statusResponse)
      }
    )
  )

  # Retorna sem valor quando o servidor e encerrado
  return(invisible(NULL))
}
####
## Fim
#
