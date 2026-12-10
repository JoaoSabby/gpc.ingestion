ConfigPipeline <- function(configFile = "config.yaml"){

  ## Le a configuracao do projeto
  pipelineConfig <- ReadYamlFile(configFile)

  ## Chaves obrigatorias
  requiredKeys <- c(
    "path_input", "path_backup", "path_store", "zip_name_format", "zip_name_regex",
    "ingestion_workers"
  )
  missingKeys <- setdiff(requiredKeys, names(pipelineConfig))
  if(length(missingKeys) > 0L){
    cli_abort("Chaves ausentes em {.file {configFile}}: {.val {missingKeys}}.", call = caller_env())
  }

  ## Tipos dos valores numericos; chave vazia vira NA
  pipelineConfig$ingestion_workers <- as.integer(pipelineConfig$ingestion_workers)
  maxRejectedPct <- pipelineConfig$max_rejected_pct
  pipelineConfig$max_rejected_pct <- if(length(maxRejectedPct) == 0L){
    NA_real_
  } else {
    suppressWarnings(as.numeric(maxRejectedPct))
  }
  if(is.na(pipelineConfig$ingestion_workers) || pipelineConfig$ingestion_workers < 1L){
    cli_abort("{.field ingestion_workers} deve ser um inteiro positivo.", call = caller_env())
  }

  pipelineConfig
}
####
## Fim
#
