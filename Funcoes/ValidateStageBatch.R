ValidateStageBatch <- function(validStage, tableConstraints, ingestionContext){

  ## Conta as linhas do lote

  # Linhas lidas do arquivo
  totalRows <- as.numeric(validStage$MANIFEST$TOTAL_ROW_COUNT)

  # Linhas com ao menos uma nao conformidade ERROR
  rejectedRows <- as.numeric(validStage$MANIFEST$REJECTED_ROW_COUNT)

  # Linhas validas
  validRows <- totalRows - rejectedRows

  ## Regra 1: UPSERT nao pode ter menos linhas validas que o ultimo manifesto da tabela

  # Modo de carga total
  isUpsert <- identical(ingestionContext$LOAD_MODE, "UPSERT")

  # Ultimo manifesto da tabela em outro evento; vazio fora do UPSERT
  lastManifest <- tibble(VALID_ROW_COUNT = numeric(0))
  if(isUpsert){
    lastManifest <- Db("DI_LOAD_MANIFEST", exibirTabela = FALSE) |>
      filter(
        TABLE_CODE == !!ingestionContext$TABLE_CODE,
        ID_DI_LOAD_EVENT != !!ingestionContext$ID_DI_LOAD_EVENT
      ) |>
      arrange(desc(CREATED_AT)) |>
      head(1) |>
      select(VALID_ROW_COUNT) |>
      collect()
  }

  # Linhas validas do ultimo manifesto; ausente quando nao ha manifesto anterior
  lastValidRows <- NA_real_
  if(nrow(lastManifest) == 1L){
    lastValidRows <- as.numeric(lastManifest$VALID_ROW_COUNT)
  }

  # Lote com menos linhas validas que o ultimo manifesto
  isShrinking <- !is.na(lastValidRows) && validRows < lastValidRows

  # Interrompe quando a carga total perderia linhas
  if(isShrinking){
    cli_abort("Lote UPSERT com {validRows} linhas validas; o ultimo manifesto tem {lastValidRows}.")
  }

  ## Regra 2: chave do lote sem repeticao entre as linhas validas

  # Colunas da chave do lote
  batchKey <- tableConstraints$batch_key

  # Auditoria e view tipada do stage no catalogo qk
  auditTable <- paste0("qk.main.", validStage$TABLE_NAME, "_AUDIT")
  typedTable <- paste0("qk.main.", validStage$TABLE_NAME, "_TYPED")

  # Linhas com nao conformidade ERROR, fora da conferencia da chave
  errorLines <- tbl(DuckdbConnection(), I(auditTable)) |>
    filter(SEVERITY == "ERROR") |>
    select(LINE_NUMBER)

  # Ate dez valores da chave repetidos entre as linhas validas; sem chave, nenhum
  duplicateKeys <- tibble(N_LINES = numeric(0))
  if(length(batchKey) > 0L){
    duplicateKeys <- tbl(DuckdbConnection(), I(typedTable)) |>
      anti_join(errorLines, by = "LINE_NUMBER") |>
      count(across(all_of(batchKey)), name = "N_LINES") |>
      filter(N_LINES > 1) |>
      arrange(desc(N_LINES)) |>
      head(10) |>
      collect()
  }

  # Valores repetidos no formato chave (n linhas), para a mensagem
  duplicateLines <- paste0(
    exec(paste, !!!duplicateKeys[batchKey], sep = "|"),
    " (", duplicateKeys$N_LINES, " linhas)",
    recycle0 = TRUE
  )

  # Interrompe quando a chave do lote se repete
  if(nrow(duplicateKeys) > 0L){
    cli_abort("Chave do lote ({.val {batchKey}}) repetida em linhas validas: {duplicateLines}.")
  }

  ## Regra 3: percentual de rejeicao abaixo do limite do config.yaml, quando definido

  # Limite de linhas rejeitadas; ausente desliga a regra
  maxRejectedPct <- ConfigGet("max_rejected_pct")

  # Percentual de linhas rejeitadas
  rejectedPct <- 100 * rejectedRows / totalRows

  # Limite definido com um unico valor nao negativo
  hasLimit <- length(maxRejectedPct) == 1L && !is.na(maxRejectedPct) && maxRejectedPct >= 0

  # Interrompe quando a rejeicao passa do limite
  if(hasLimit && rejectedPct > maxRejectedPct){
    cli_abort("Lote com {round(rejectedPct, 2)}% de linhas rejeitadas; limite {maxRejectedPct}%.")
  }

  ## Reune o resultado da validacao do lote
  validBatch <- list(
    VALID_ROW_COUNT = validRows,
    REJECTED_PCT = rejectedPct,
    LAST_VALID_ROW_COUNT = lastValidRows,
    BATCH_KEY = batchKey
  )

  # Retorna as contagens e a chave do lote
  return(validBatch)
}
####
## Fim
#
