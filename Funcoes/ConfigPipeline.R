ConfigPipeline <- function(configFile = "config.yaml"){

  ## Le o arquivo de configuracao do projeto
  pipelineConfig <- ReadYamlFile(
    yamlFile = configFile
  )

  ## Confere as chaves obrigatorias

  # Chaves que devem existir no arquivo de configuracao
  requiredKeys <- c(
    "path_input",
    "path_backup",
    "path_store",
    "path_report",
    "zip_name_format",
    "zip_name_regex",
    "data_file_name",
    "layout_file_name",
    "ingestion_workers",
    "enum_max_distinct",
    "top_values_n",
    "report_profile_months",
    "report_audit_sample_lines",
    "report_drift_min_months",
    "report_palette",
    "visual_mode",
    "visual_host",
    "visual_port"
  )

  # Chaves obrigatorias ausentes no arquivo
  missingKeys <- setdiff(requiredKeys, names(pipelineConfig))

  # Interrompe quando alguma chave obrigatoria esta ausente
  if(length(missingKeys) > 0L){
    cli_abort(
      "Chaves ausentes em {.file {configFile}}: {.val {missingKeys}}.",
      call = caller_env()
    )
  }

  ## Confere os valores antes da conversao de tipo

  # Chaves que devem ser inteiros positivos
  positiveIntegerKeys <- c(
    "ingestion_workers",
    "enum_max_distinct",
    "top_values_n",
    "report_profile_months",
    "report_audit_sample_lines",
    "report_drift_min_months",
    "visual_port"
  )

  # Chaves com um unico valor no formato de inteiro positivo
  isPositiveInteger <- map_lgl(
    .x = pipelineConfig[positiveIntegerKeys],
    .f = function(keyValue) isTRUE(grepl("^[1-9][0-9]*$", keyValue))
  )

  # Interrompe quando alguma chave nao e inteiro positivo
  if(!all(isPositiveInteger)){
    cli_abort(
      "Devem ser inteiros positivos: {.field {positiveIntegerKeys[!isPositiveInteger]}}.",
      call = caller_env()
    )
  }

  # Limite de linhas rejeitadas; chave vazia ou ausente desliga a regra
  maxRejectedPct <- pipelineConfig$max_rejected_pct %||% NA

  # Limite vazio
  isEmptyLimit <- isTRUE(is.na(maxRejectedPct))

  # Limite com um unico valor numerico nao negativo
  isNumericLimit <- isTRUE(grepl("^[0-9]+([.][0-9]+)?$", maxRejectedPct))

  # Interrompe quando o limite nao e vazio nem numerico
  if(!isEmptyLimit && !isNumericLimit){
    cli_abort(
      "{.field max_rejected_pct} deve ser vazio ou um percentual numerico.",
      call = caller_env()
    )
  }

  ## Converte os valores para os tipos usados no processamento

  # Inteiros positivos ja conferidos
  pipelineConfig[positiveIntegerKeys] <- map(
    .x = pipelineConfig[positiveIntegerKeys],
    .f = as.integer
  )

  # Modo visual: ligado somente quando a chave e verdadeira
  pipelineConfig$visual_mode <- isTRUE(as.logical(pipelineConfig$visual_mode))

  # Limite de linhas rejeitadas ja conferido
  pipelineConfig$max_rejected_pct <- as.numeric(maxRejectedPct)

  ## Confere a paleta do painel

  # Paleta do painel, com as cores na ordem das series
  reportPalette <- pipelineConfig$report_palette

  # Paleta com ao menos oito cores
  hasEnoughColors <- length(reportPalette) >= 8L

  # Todas as cores no formato hexadecimal #RRGGBB
  isHexPalette <- all(str_detect(reportPalette, "^#[0-9A-Fa-f]{6}$"))

  # Interrompe quando a paleta e invalida
  if(!hasEnoughColors || !isHexPalette){
    cli_abort(
      "{.field report_palette} deve ter ao menos oito cores no formato #RRGGBB.",
      call = caller_env()
    )
  }

  ## Grava cada chave da configuracao conferida no armazenamento da configuracao
  ConfigLoad(pipelineConfig)

  # Retorna TRUE: configuracao gravada
  return(invisible(TRUE))
}
####
## Fim
#
