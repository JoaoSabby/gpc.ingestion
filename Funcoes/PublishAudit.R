PublishAudit <- function(stageExceptions){

  ## Grava as pendencias de auditoria: uma linha por linha do arquivo com apontamento, com o
  ## registro bruto e os apontamentos numerados em JSON
  LoggerPipelineBlock(paste(
    "Grava as pendencias de auditoria: uma linha por linha do arquivo com apontamento, com o",
    "registro bruto e os apontamentos numerados em JSON"
  ))
  DuckdbExecuteTemplate(
    fileTemplate = "duckdb_insert_DI_INGEST_AUDIT.sql",
    tagsTemplate = list(
      tag_ingest_run_id = stageExceptions$ID_DI_INGEST_RUN,
      tag_manifest_id = stageExceptions$ID_DI_INGEST_MANIFEST,
      tag_table_name = stageExceptions$TABLE_NAME
    )
  )

  ## Conta as linhas lidas, validas e rejeitadas da entrega
  LoggerPipelineBlock("Conta as linhas lidas, validas e rejeitadas da entrega")

  # Linhas com apontamento: conversao, codificacao, campos, chave repetida e constraints
  rejectedRowCount <- tbl(DuckdbConnection(), I(stageExceptions$SOURCE_TABLE)) |>
    filter(sql("len(FINDINGS) > 0")) |>
    count() |>
    DbPull("n") |>
    as.integer64()

  # Linhas sem apontamento
  validRowCount <- stageExceptions$TOTAL_ROW_COUNT - rejectedRowCount

  ## Confere a auditoria gravada
  LoggerPipelineBlock("Confere a auditoria gravada")

  # Pendencias gravadas para o manifesto
  auditRowCount <- Db("DI_INGEST_AUDIT", exibirTabela = FALSE) |>
    filter(
      ID_DI_INGEST_RUN == !!stageExceptions$ID_DI_INGEST_RUN,
      ID_DI_INGEST_MANIFEST == !!stageExceptions$ID_DI_INGEST_MANIFEST
    ) |>
    count() |>
    DbPull("n") |>
    as.integer64()

  # Interrompe quando a auditoria nao tem uma linha por linha rejeitada
  if(auditRowCount != rejectedRowCount){
    cli_abort("Auditoria com {auditRowCount} linhas; esperado {rejectedRowCount}.")
  }

  ## Registra as contagens no log do pipeline
  LoggerPipelineBlock(
    blockDescription = "Registra as contagens no log do pipeline",
    TABLE_NAME = stageExceptions$TABLE_NAME,
    TOTAL_ROW_COUNT = stageExceptions$TOTAL_ROW_COUNT,
    VALID_ROW_COUNT = validRowCount,
    REJECTED_ROW_COUNT = rejectedRowCount
  )

  ## Monta a auditoria gravada: _STAGE validada e contagens da entrega
  LoggerPipelineBlock("Monta a auditoria gravada: _STAGE validada e contagens da entrega")
  auditTable <- stageExceptions |>
    mutate(
      VALID_ROW_COUNT = validRowCount,
      REJECTED_ROW_COUNT = rejectedRowCount
    )

  # Retorna a auditoria gravada com as contagens da entrega
  return(auditTable)
}
####
## Fim
#
