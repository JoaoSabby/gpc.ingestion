ReadIngestionContext <- function(contextFile){

  ## Valida o arquivo de contexto do evento
  if(!is.character(contextFile) || length(contextFile) != 1L || !nzchar(contextFile)){
    cli_abort(
      "Execute o pipeline pela {.fn RunPipeline}, que informa o contexto.",
      call = caller_env()
    )
  }

  ## Le o contexto gravado pela ConfigureLoadEvent
  ingestionContext <- ReadYamlFile(contextFile)
  requiredKeys <- c(
    "ID_DI_LOAD_EVENT", "TABLE_CODE", "TABLE_NAME", "LOAD_MODE", "DATA_REFERENCIA", "SOURCE_ZIP",
    "PATH_EXTRACT", "ENUM_MAX_DISTINCT", "TOP_VALUES_N"
  )
  missingKeys <- setdiff(requiredKeys, names(ingestionContext))
  if(length(missingKeys) > 0L){
    cli_abort(
      "Chaves ausentes em {.path {contextFile}}: {.val {missingKeys}}.",
      call = caller_env()
    )
  }
  if(!ingestionContext$LOAD_MODE %in% c("APPEND", "UPSERT")){
    cli_abort("Modo de carga invalido: {.val {ingestionContext$LOAD_MODE}}.", call = caller_env())
  }

  ## Tipos dos valores
  ingestionContext$DATA_REFERENCIA <- as.Date(as.character(ingestionContext$DATA_REFERENCIA))
  ingestionContext$BATCH_NUM <- as.integer(ingestionContext$BATCH_NUM)
  ingestionContext$ENUM_MAX_DISTINCT <- as.integer(ingestionContext$ENUM_MAX_DISTINCT)
  ingestionContext$TOP_VALUES_N <- as.integer(ingestionContext$TOP_VALUES_N)
  maxRejectedPct <- as.numeric(ingestionContext$MAX_REJECTED_PCT)
  hasLimit <- length(maxRejectedPct) == 1L && !is.na(maxRejectedPct) && maxRejectedPct >= 0
  ingestionContext$MAX_REJECTED_PCT <- if(hasLimit) maxRejectedPct else NA_real_

  ingestionContext
}
####
## Fim
#
