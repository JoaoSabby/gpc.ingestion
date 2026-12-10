ValidateStageBatch <- function(validStage, tableConstraints, ingestionContext){

  ## Contagens do lote
  totalRows <- as.numeric(validStage$MANIFEST$TOTAL_ROW_COUNT)
  rejectedRows <- as.numeric(validStage$MANIFEST$REJECTED_ROW_COUNT)
  validRows <- totalRows - rejectedRows

  ## Regra 1: UPSERT nao pode ter menos linhas validas que o ultimo manifesto da tabela
  lastValidRows <- NA_real_
  if(identical(ingestionContext$LOAD_MODE, "UPSERT")){
    lastManifest <- DuckdbOracleQuery(TemplateRender(
      fileTemplate = "oracle_select_DI_LOAD_MANIFEST_LAST.sql",
      tagsTemplate = list(
        tag_table_code = ingestionContext$TABLE_CODE,
        tag_event_id = ingestionContext$ID_DI_LOAD_EVENT
      )
    ))
    if(nrow(lastManifest) == 1L){
      lastValidRows <- as.numeric(lastManifest$VALID_ROW_COUNT)
    }
  }
  if(!is.na(lastValidRows) && validRows < lastValidRows){
    cli_abort(c(
      "Lote UPSERT com {validRows} linhas validas; o ultimo manifesto tem {lastValidRows}.",
      "i" = "Uma carga total nao pode perder linhas."
    ))
  }

  ## Regra 2: chave do lote sem repeticao entre as linhas validas
  batchKey <- tableConstraints$batch_key
  if(length(batchKey) > 0L){
    duplicateKeys <- DuckdbGetQuery(TemplateRender(
      fileTemplate = "duckdb_select_TABLE_DUPLICATE_KEY.sql",
      tagsTemplate = list(
        tag_table_name = validStage$TABLE_NAME,
        tag_key_columns = paste(sprintf('"%s"', batchKey), collapse = ", ")
      )
    ))
    if(nrow(duplicateKeys) > 0L){
      duplicateLines <- sprintf(
        "%s (%d linhas)", duplicateKeys$KEY_VALUE, as.integer(duplicateKeys$N_LINES)
      )
      cli_abort(c(
        "Chave do lote ({.val {batchKey}}) repetida em linhas validas.",
        setNames(gsub("}", "}}", gsub("{", "{{", duplicateLines, fixed = TRUE), fixed = TRUE),
          rep("x", length(duplicateLines)))
      ))
    }
  }

  ## Regra 3: percentual de rejeicao abaixo do limite do config.yaml, quando definido
  maxRejectedPct <- ingestionContext$MAX_REJECTED_PCT
  rejectedPct <- 100 * rejectedRows / totalRows
  if(!is.na(maxRejectedPct) && rejectedPct > maxRejectedPct){
    cli_abort("Lote com {round(rejectedPct, 2)}% de linhas rejeitadas; limite {maxRejectedPct}%.")
  }

  list(
    VALID_ROW_COUNT = validRows,
    REJECTED_PCT = rejectedPct,
    LAST_VALID_ROW_COUNT = lastValidRows,
    BATCH_KEY = batchKey
  )
}
####
## Fim
#
