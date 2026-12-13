ValidateTableRules <- function(rawTable, auditTable, tableStructure){

  ## Regra 1: percentual de rejeicao abaixo do limite do config.yaml, quando definido

  # Linhas sem nao conformidade
  validRowCount <- rawTable$TOTAL_ROW_COUNT - auditTable$REJECTED_ROW_COUNT

  # Percentual de linhas rejeitadas, com duas casas decimais
  rejectedPct <- round(100 * auditTable$REJECTED_ROW_COUNT / rawTable$TOTAL_ROW_COUNT, 2L)

  # Limite de linhas rejeitadas; vazio desliga a regra
  maxRejectedPct <- ConfigGet("max_rejected_pct")

  # Interrompe quando a rejeicao passa do limite definido
  if(length(maxRejectedPct) == 1L && rejectedPct > maxRejectedPct){
    cli_abort("Tabela com {rejectedPct}% de linhas rejeitadas; limite {maxRejectedPct}%.")
  }

  ## Regra 2: UPSERT nao pode ter menos linhas validas que o ultimo manifesto da tabela

  # Linhas validas do ultimo manifesto da tabela no UPSERT; vazio no APPEND ou sem manifesto
  lastValidRowCount <- integer64(0L)

  # No UPSERT, le o ultimo manifesto pelo mes e pelo UUIDv7, ordenado no tempo
  if(identical(ConfigGet("ingestion_table")$LOAD_MODE, "UPSERT")){
    lastValidRowCount <- Db("DI_INGEST_MANIFEST", exibirTabela = FALSE) |>
      filter(TABLE_CODE == !!auditTable$TABLE_CODE) |>
      arrange(desc(DATA_REFERENCIA), desc(ID_DI_INGEST_MANIFEST)) |>
      head(1L) |>
      pull(VALID_ROW_COUNT) |>
      as.integer64()
  }

  # Interrompe quando a carga total perderia linhas
  if(length(lastValidRowCount) == 1L && validRowCount < lastValidRowCount){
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
