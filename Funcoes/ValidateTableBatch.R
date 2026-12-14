ValidateTableBatch <- function(sourceTable, tableStructure){

  ## Confere que o arquivo nao traz coluna ausente na tabela de destino
  LoggerPipelineBlock("Confere que o arquivo nao traz coluna ausente na tabela de destino")

  # Colunas carregadas do arquivo, sem as colunas tecnicas
  sourceColumns <- setdiff(
    tbl(DuckdbConnection(), I(sourceTable$SOURCE_TABLE)) |>
      colnames(),
    c("LINE_NUMBER", "LINE_TEXT", "FINDINGS")
  )

  # Colunas do arquivo que a tabela de destino nao tem
  extraColumns <- setdiff(sourceColumns, tableStructure$COLUMNS[[1L]]$COLUMN_NAME)

  # Tabela de destino para a mensagem
  targetTableName <- paste0("BDQ.", sourceTable$TABLE_NAME)

  # Interrompe quando o arquivo traz coluna nova, que reprova a carga
  if(length(extraColumns) > 0L){
    cli_abort("EXTRA_COLUMN: colunas ausentes em {.val {targetTableName}}: {.val {extraColumns}}.")
  }

  ## Regra do MERGE: o arquivo nao pode ser de mes anterior ao da ultima entrega concluida
  LoggerPipelineBlock(
    "Regra do MERGE: o arquivo nao pode ser de mes anterior ao da ultima entrega concluida"
  )

  # Ultima entrega concluida da tabela no MERGE; vazia no APPEND ou sem entrega
  lastManifest <- tibble(DATA_REFERENCIA = as_date(character(0L)))

  # No MERGE, le o mes da ultima entrega concluida
  if(identical(sourceTable$LOAD_MODE, "MERGE")){
    lastManifest <- Db("DI_INGEST_MANIFEST", exibirTabela = FALSE) |>
      filter(
        TABLE_CODE == !!sourceTable$TABLE_CODE,
        INGEST_PHASE == "CONCLUDED"
      ) |>
      arrange(desc(DATA_REFERENCIA)) |>
      head(1L) |>
      select(DATA_REFERENCIA) |>
      DbCollect()
  }

  # Tabela com entrega concluida no MERGE
  hasLastManifest <- (nrow(lastManifest) == 1L)

  # Mes da ultima entrega concluida
  lastMonthLoaded <- as_date(lastManifest$DATA_REFERENCIA, tz = "UTC")

  # Mes do arquivo anterior ao da ultima entrega concluida
  isOlderMonth <- hasLastManifest && (as_date(sourceTable$DATA_REFERENCIA) < lastMonthLoaded)

  # Interrompe quando o MERGE voltaria a tabela a uma versao anterior
  if(isOlderMonth){
    cli_abort("MERGE do mês {sourceTable$DATA_REFERENCIA}; última entrega: {lastMonthLoaded}.")
  }

  ## Aponta as linhas sem outro apontamento que repetem a chave unica da tabela
  LoggerPipelineBlock("Aponta as linhas sem outro apontamento que repetem a chave unica da tabela")

  # Colunas da chave unica da tabela
  uniqueKey <- tableStructure$UNIQUE_KEY[[1L]]

  # Tabela sem chave unica: nenhuma linha com chave repetida
  duplicateRowCount <- as.integer64(0L)

  # Com chave, conta as linhas sem apontamento cuja chave se repete
  if(length(uniqueKey) > 0L){
    duplicateRowCount <- tbl(DuckdbConnection(), I(sourceTable$SOURCE_TABLE)) |>
      filter(sql("len(FINDINGS) = 0")) |>
      count(across(all_of(uniqueKey))) |>
      filter(n > 1L) |>
      summarise(DUPLICATE_ROW_COUNT = coalesce(sum(n, na.rm = TRUE), 0L)) |>
      DbPull("DUPLICATE_ROW_COUNT") |>
      as.integer64()
  }

  # Chave entre aspas
  keyQuoted <- paste0('"', uniqueKey, '"')

  # Com chave repetida, acrescenta o apontamento DUPLICATE_KEY em todas as linhas da chave
  if(duplicateRowCount > 0L){
    DuckdbExecuteTemplate(
      fileTemplate = "duckdb_update_TABLE_DUPLICATE_KEY.sql",
      tagsTemplate = list(
        tag_table_name = sourceTable$TABLE_NAME,
        tag_key_columns = stri_flatten(keyQuoted, collapse = ", "),
        tag_key_names = stri_flatten(uniqueKey, collapse = ", "),
        tag_key_text = paste0(
          "concat_ws('|', ",
          stri_flatten(paste0("CAST(", keyQuoted, " AS VARCHAR)"), collapse = ", "),
          ")"
        )
      )
    )
  }

  ## Registra a validacao do arquivo no log do pipeline
  LoggerPipelineBlock(
    blockDescription = "Registra a validacao do arquivo no log do pipeline",
    SOURCE_TABLE = sourceTable$SOURCE_TABLE,
    DUPLICATE_ROW_COUNT = duplicateRowCount
  )

  ## Monta a tabela validada: tabela carregada e linhas com chave repetida
  LoggerPipelineBlock("Monta a tabela validada: tabela carregada e linhas com chave repetida")
  validatedTable <- sourceTable |>
    mutate(DUPLICATE_ROW_COUNT = duplicateRowCount)

  # Retorna a tabela validada
  return(validatedTable)
}
####
## Fim
#
