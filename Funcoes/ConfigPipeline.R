ConfigPipeline <- function(configFile = "config.yaml"){

  ## Le a configuracao do projeto
  pipelineConfig <- ReadYamlFile(configFile)

  ## Chaves obrigatorias
  requiredKeys <- c(
    "path_input", "path_backup", "path_store", "zip_name_format", "zip_name_regex",
    "ingestion_workers", "enum_max_distinct", "top_values_n"
  )
  missingKeys <- setdiff(requiredKeys, names(pipelineConfig))
  if(length(missingKeys) > 0L){
    cli_abort("Chaves ausentes em {.file {configFile}}: {.val {missingKeys}}.", call = caller_env())
  }

  ## Tipos dos valores numericos; chave vazia vira NA
  countKeys <- c("ingestion_workers", "enum_max_distinct", "top_values_n")
  pipelineConfig[countKeys] <- lapply(
    pipelineConfig[countKeys], function(keyValue) suppressWarnings(as.integer(keyValue))
  )
  maxRejectedPct <- pipelineConfig$max_rejected_pct
  pipelineConfig$max_rejected_pct <- if(length(maxRejectedPct) == 0L){
    NA_real_
  } else {
    suppressWarnings(as.numeric(maxRejectedPct))
  }
  isPositiveCount <- vapply(
    pipelineConfig[countKeys],
    function(keyValue) length(keyValue) == 1L && !is.na(keyValue) && keyValue >= 1L,
    logical(1)
  )
  if(!all(isPositiveCount)){
    cli_abort(
      "Devem ser inteiros positivos: {.field {countKeys[!isPositiveCount]}}.",
      call = caller_env()
    )
  }

  pipelineConfig
}
####
## Fim
#
