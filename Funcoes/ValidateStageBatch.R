ValidateStageBatch <- function(validStage, tableConstraints){

  ## Le a tabela do mes gravada pela IngestCurrent
  ingestionTable <- ConfigGet("ingestion_table")

  ## Conta as linhas do lote

  # Linhas lidas do arquivo
  totalRows <- as.numeric(validStage$MANIFEST$TOTAL_ROW_COUNT)

  # Linhas com ao menos uma nao conformidade
  rejectedRows <- as.numeric(validStage$MANIFEST$REJECTED_ROW_COUNT)

  # Linhas validas
  validRows <- totalRows - rejectedRows

  ## Regra 1: coluna do arquivo fora da tabela de destino reprova a carga

  # Auditoria do stage no catalogo qk
  auditTable <- paste0("qk.main.", validStage$TABLE_NAME, "_AUDIT")

  # Colunas do arquivo que nao existem no destino
  extraColumns <- tbl(DuckdbConnection(), I(auditTable)) |>
    filter(CONSTRAINT_TYPE == "EXTRA_COLUMN") |>
    pull(COLUMN_NAME)

  # Interrompe quando o arquivo traz coluna nova
  if(length(extraColumns) > 0L){
    cli_abort("Arquivo com coluna fora da tabela de destino: {.val {extraColumns}}.")
  }

  ## Regra 2: UPSERT nao pode ter menos linhas validas que o ultimo manifesto da tabela

  # Modo de carga total
  isUpsert <- identical(ingestionTable$LOAD_MODE, "UPSERT")

  # Ultimo manifesto da tabela; fora do UPSERT, nenhum
  lastManifest <- tibble(VALID_ROW_COUNT = numeric(0))

  # No UPSERT, le o ultimo manifesto pelo mes e pelo UUIDv7, ordenado no tempo
  if(isUpsert){
    lastManifest <- Db("DI_INGEST_MANIFEST", exibirTabela = FALSE) |>
      filter(
        TABLE_CODE == !!ingestionTable$TABLE_CODE
      ) |>
      arrange(desc(DATA_REFERENCIA), desc(ID_DI_INGEST_MANIFEST)) |>
      head(1) |>
      select(VALID_ROW_COUNT) |>
      collect()
  }

  # Linhas validas do ultimo manifesto; ausente quando nao ha manifesto anterior
  lastValidRows <- NA_real_

  # Usa a contagem do manifesto anterior, quando existir
  if(nrow(lastManifest) == 1L){
    lastValidRows <- as.numeric(lastManifest$VALID_ROW_COUNT)
  }

  # Lote com menos linhas validas que o ultimo manifesto
  isShrinking <- !is.na(lastValidRows) && validRows < lastValidRows

  # Interrompe quando a carga total perderia linhas
  if(isShrinking){
    cli_abort(
      "Lote UPSERT com {validRows} linhas válidas; o último manifesto tem {lastValidRows}."
    )
  }

  ## Regra 3: chave do lote sem repeticao entre as linhas validas

  # Colunas da chave do lote
  batchKey <- tableConstraints$batch_key

  # View tipada do stage no catalogo qk
  typedTable <- paste0("qk.main.", validStage$TABLE_NAME, "_TYPED")

  # Linhas rejeitadas, fora da conferencia da chave
  errorLines <- tbl(DuckdbConnection(), I(auditTable)) |>
    filter(LINE_NUMBER > 0) |>
    select(LINE_NUMBER)

  # Valores da chave repetidos entre as linhas validas; sem chave, nenhum
  duplicateKeys <- tibble(N_LINES = numeric(0))

  # Com chave, le ate dez valores repetidos, dos mais frequentes aos menos frequentes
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
    cli_abort("Chave do lote ({.val {batchKey}}) repetida em linhas válidas: {duplicateLines}.")
  }

  ## Regra 4: percentual de rejeicao abaixo do limite do config.yaml, quando definido

  # Limite de linhas rejeitadas; ausente desliga a regra
  maxRejectedPct <- ConfigGet("max_rejected_pct")

  # Percentual de linhas rejeitadas
  rejectedPct <- 100 * rejectedRows / totalRows

  # Percentual com duas casas decimais, para a mensagem
  rejectedPctText <- round(rejectedPct, 2L)

  # Limite definido com um unico valor nao negativo
  hasLimit <- length(maxRejectedPct) == 1L && !is.na(maxRejectedPct) && maxRejectedPct >= 0

  # Rejeicao acima do limite definido
  isAboveLimit <- hasLimit && rejectedPct > maxRejectedPct

  # Interrompe quando a rejeicao passa do limite
  if(isAboveLimit){
    cli_abort("Lote com {rejectedPctText}% de linhas rejeitadas; limite {maxRejectedPct}%.")
  }

  ## Reune o resultado da validacao do lote
  validBatch <- list(
    VALID_ROW_COUNT      = validRows,
    REJECTED_PCT         = rejectedPct,
    LAST_VALID_ROW_COUNT = lastValidRows,
    BATCH_KEY            = batchKey
  )

  # Retorna as contagens e a chave do lote
  return(validBatch)
}
####
## Fim
#
