ShowIngestionReport <- function(ingestionResults){

  ## Uma linha por tabela e mes
  reportLines <- sprintf(
    "%s %s %s %s %s",
    ingestionResults$TABLE_CODE, ingestionResults$DATA_REFERENCIA, ingestionResults$LOAD_STATUS,
    ifelse(
      is.na(ingestionResults$LOADED_ROW_COUNT), "",
      sprintf("%.0f linhas", ingestionResults$LOADED_ROW_COUNT)
    ),
    ingestionResults$MESSAGE
  )
  reportLines <- gsub("}", "}}", gsub("{", "{{", reportLines, fixed = TRUE), fixed = TRUE)
  reportBullets <- c(COMPLETE = "v", SKIPPED = "i", FAIL = "x")[ingestionResults$LOAD_STATUS]

  ## Falha em qualquer tabela encerra a task com erro
  isFail <- ingestionResults$LOAD_STATUS == "FAIL"
  if(any(isFail)){
    cli_abort(c(
      "Ingestao com {sum(isFail)} falha{?s} em {nrow(ingestionResults)} tabela{?s}.",
      setNames(reportLines, reportBullets)
    ), call = caller_env())
  }
  cli_inform(c(
    "Ingestao concluida: {nrow(ingestionResults)} tabela{?s}.",
    setNames(reportLines, reportBullets)
  ))

  invisible(ingestionResults)
}
####
## Fim
#
