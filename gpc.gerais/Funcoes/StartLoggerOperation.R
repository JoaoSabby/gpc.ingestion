StartLoggerOperation <- function(){

  ## Configura o logger do processo que executa o passo

  # Registra a partir do nivel INFO
  log_threshold(INFO)

  # Mensagem em JSON a partir dos campos nomeados passados ao log_info
  log_formatter(formatter_json)

  # Uma linha JSON por registro, com instante, nivel, passo e processo antes dos campos
  log_layout(layout_json_parser(
    fields = c(
      LOG_TIME   = "time",
      LOG_LEVEL  = "level",
      STEP_NAME  = "fn",
      PROCESS_ID = "pid"
    )
  ))

  # Grava no arquivo do log na pasta logger do store, criada pela RunPipeline
  log_appender(appender_file(file.path(tar_path_store(), "logger", "pipeline.log")))

  # Retorna ao concluir a configuracao
  return(invisible(TRUE))
}
####
## Fim
#
