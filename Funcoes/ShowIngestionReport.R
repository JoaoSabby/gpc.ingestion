ShowIngestionReport <- function(ingestionResults){

  ## Monta uma linha por tabela e mes

  # Linhas carregadas no formato brasileiro; vazio quando nao houve carga
  loadedRows <- paste(FormatDashboardNumber(ingestionResults$LOADED_ROW_COUNT), "linhas")
  loadedRows[is.na(ingestionResults$LOADED_ROW_COUNT)] <- ""

  # Tabela, mes, situacao, linhas e mensagem
  reportLines <- paste(
    ingestionResults$TABLE_CODE,
    ingestionResults$DATA_REFERENCIA,
    ingestionResults$LOAD_STATUS,
    loadedRows,
    ingestionResults$MESSAGE
  )

  ## Exibe as linhas com o marcador da situacao

  # Marcador de cada situacao
  statusAlerts <- list(
    COMPLETE = cli_alert_success,
    SKIPPED = cli_alert_info,
    FAIL = cli_alert_danger
  )

  # Uma mensagem por linha; o texto entra como valor e nao e interpretado pelo cli
  walk2(
    .x = reportLines,
    .y = ingestionResults$LOAD_STATUS,
    .f = function(reportLine, loadStatus) statusAlerts[[loadStatus]]("{reportLine}")
  )

  ## Conta as falhas

  # Quantidade de tabelas processadas
  tableCount <- nrow(ingestionResults)

  # Quantidade de tabelas com falha
  failCount <- sum(ingestionResults$LOAD_STATUS == "FAIL")

  ## Informa o total; a IngestCurrent interrompe a execucao quando ha falha
  cli_inform("Ingestão: {tableCount} tabela{?s}, {failCount} falha{?s}.")

  # Retorna os resultados exibidos
  return(invisible(ingestionResults))
}
####
## Fim
#
