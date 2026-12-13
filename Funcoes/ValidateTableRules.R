ValidateTableRules <- function(rawTable, auditTable, tableStructure){

  ## Regra 1: percentual de rejeicao abaixo do limite do config.yaml, quando definido

  # Linhas sem nao conformidade
  validRowCount <- rawTable$TOTAL_ROW_COUNT - auditTable$REJECTED_ROW_COUNT

  # Percentual de linhas rejeitadas, sem arredondamento, usado na decisao
  rejectedPct <- 100L * as.numeric(auditTable$REJECTED_ROW_COUNT) /
    as.numeric(rawTable$TOTAL_ROW_COUNT)

  # Limite de linhas rejeitadas; vazio desliga a regra
  maxRejectedPct <- ConfigGet("max_rejected_pct")

  # Rejeicao acima do limite definido
  isAboveLimit <- isTRUE(rejectedPct > maxRejectedPct)

  # Percentual com duas casas decimais, so para a mensagem
  rejectedPctText <- round(
    x = rejectedPct,
    digits = 2L
  )

  # Interrompe quando a rejeicao passa do limite definido
  if(isAboveLimit){
    cli_abort("Tabela com {rejectedPctText}% de linhas rejeitadas; limite {maxRejectedPct}%.")
  }

  ## Regra 2: UPSERT nao pode voltar a um mes anterior nem ter menos linhas validas que o
  ## ultimo manifesto da tabela

  # Ultimo manifesto da tabela no UPSERT; vazio no APPEND ou sem manifesto
  lastManifest <- tibble(
    DATA_REFERENCIA = as_date(character(0L)),
    VALID_ROW_COUNT = integer64(0L)
  )

  # No UPSERT, le o ultimo manifesto pelo mes e pelo UUIDv7, ordenado no tempo
  if(identical(ConfigGet("ingestion_table")$LOAD_MODE, "UPSERT")){
    lastManifest <- Db("DI_INGEST_MANIFEST", exibirTabela = FALSE) |>
      filter(TABLE_CODE == !!auditTable$TABLE_CODE) |>
      arrange(desc(DATA_REFERENCIA), desc(ID_DI_INGEST_MANIFEST)) |>
      head(1L) |>
      select(DATA_REFERENCIA, VALID_ROW_COUNT) |>
      collect()
  }

  # Tabela com manifesto anterior no UPSERT
  hasLastManifest <- (nrow(lastManifest) == 1L)

  # Mes do ultimo manifesto
  lastMonthLoaded <- as_date(lastManifest$DATA_REFERENCIA, tz = "UTC")

  # Linhas validas do ultimo manifesto
  lastValidRowCount <- as.integer64(lastManifest$VALID_ROW_COUNT)

  # Mes da carga anterior ao do ultimo manifesto
  isOlderMonth <- hasLastManifest && (as_date(auditTable$DATA_REFERENCIA) < lastMonthLoaded)

  # Interrompe quando a carga total substituiria uma versao mais recente
  if(isOlderMonth){
    cli_abort("UPSERT do mês {auditTable$DATA_REFERENCIA}; último manifesto: {lastMonthLoaded}.")
  }

  # Carga com menos linhas validas que o ultimo manifesto
  isFewerRows <- hasLastManifest && (validRowCount < lastValidRowCount)

  # Interrompe quando a carga total perderia linhas
  if(isFewerRows){
    cli_abort("UPSERT com {validRowCount} linhas válidas; último manifesto: {lastValidRowCount}.")
  }

  ## Regra 3: chave unica da tabela sem repeticao entre as linhas validas

  # Colunas da chave unica da tabela
  uniqueKey <- tableStructure$UNIQUE_KEY[[1L]]

  # Valores da chave repetidos entre as linhas validas; sem chave, nenhum
  duplicateKeyCount <- as.integer64(0L)

  # Com chave, conta os valores repetidos fora das linhas rejeitadas
  if(length(uniqueKey) > 0L){
    duplicateKeyCount <- tbl(
      DuckdbConnection(),
      I(paste0("qk.main.", auditTable$TABLE_NAME, "_TYPED"))
    ) |>
      anti_join(
        tbl(DuckdbConnection(), I(paste0("qk.main.", auditTable$TABLE_NAME, "_AUDIT"))),
        by = "LINE_NUMBER"
      ) |>
      count(across(all_of(uniqueKey))) |>
      filter(n > 1L) |>
      summarise(DUPLICATE_KEY_COUNT = n()) |>
      pull(DUPLICATE_KEY_COUNT) |>
      as.integer64()
  }

  # Interrompe quando a chave unica da tabela se repete
  if(duplicateKeyCount > 0L){
    cli_abort("Chave única {.val {uniqueKey}} repetida em {duplicateKeyCount} valores.")
  }

  ## Monta a tabela validada: chave da carga, tabela de destino e linhas validas
  tableRules <- tibble(
    TABLE_CODE = auditTable$TABLE_CODE,
    DATA_REFERENCIA = auditTable$DATA_REFERENCIA,
    TABLE_NAME = auditTable$TABLE_NAME,
    VALID_ROW_COUNT = validRowCount
  )

  # Retorna a tabela validada
  return(tableRules)
}
####
## Fim
#
