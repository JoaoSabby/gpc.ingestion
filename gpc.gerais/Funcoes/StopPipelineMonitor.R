StopPipelineMonitor <- function(monitorProcess, graceSeconds = 3){

  ## Sem painel aberto, nada a encerrar
  if(is.null(monitorProcess)){
    return(invisible(NULL))
  }

  ## Espera uma leitura final da pagina antes de encerrar o servidor
  if(monitorProcess$is_alive()){
    Sys.sleep(graceSeconds)
  }
  monitorProcess$kill()
  invisible(NULL)
}
####
## Fim
#
