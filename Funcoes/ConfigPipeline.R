ConfigPipeline <- function(configFile = "config.yaml"){

  ## Le a configuracao do projeto
  pipelineConfig <- ReadYamlFile(configFile)

  ## Chaves obrigatorias
  requiredKeys <- c(
    "path_input", "path_backup", "path_store", "zip_name_format", "zip_name_regex",
    "ingestion_workers", "enum_max_distinct", "top_values_n", "path_report",
    "report_profile_months", "report_audit_sample_lines", "report_drift_min_months",
    "report_palette", "visual_mode", "visual_host", "visual_port"
  )
  missingKeys <- setdiff(requiredKeys, names(pipelineConfig))
  if(length(missingKeys) > 0L){
    cli_abort("Chaves ausentes em {.file {configFile}}: {.val {missingKeys}}.", call = caller_env())
  }

  ## Tipos dos valores numericos; chave vazia vira NA
  countKeys <- c(
    "ingestion_workers", "enum_max_distinct", "top_values_n", "report_profile_months",
    "report_audit_sample_lines", "report_drift_min_months"
  )
  pipelineConfig[countKeys] <- lapply(
    pipelineConfig[countKeys], function(keyValue) suppressWarnings(as.integer(keyValue))
  )
  pipelineConfig$visual_mode <- isTRUE(as.logical(pipelineConfig$visual_mode))
  pipelineConfig$visual_port <- suppressWarnings(as.integer(pipelineConfig$visual_port))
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

  ## Paleta do painel: ao menos oito cores hexadecimais, na ordem das series
  reportPalette <- pipelineConfig$report_palette
  if(length(reportPalette) < 8L || !all(grepl("^#[0-9A-Fa-f]{6}$", reportPalette))){
    cli_abort(
      "{.field report_palette} deve ter ao menos oito cores no formato #RRGGBB.",
      call = caller_env()
    )
  }

  pipelineConfig
}
####
## Fim
#
