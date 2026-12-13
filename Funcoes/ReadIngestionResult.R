ReadIngestionResult <- function(ingestionTable, pipelineResult = NULL){

  ## Le o manifesto da tabela no mes gravado nesta execucao
  runManifest <- Db("DI_INGEST_MANIFEST", exibirTabela = FALSE) |>
    filter(
      ID_DI_INGEST_RUN == !!ConfigGet("ingest_run_id"),
      TABLE_CODE == !!ingestionTable$TABLE_CODE
    ) |>
    select(INGEST_PHASE, LOADED_ROW_COUNT, ID_DI_INGEST_MANIFEST_ORIGINAL) |>
    collect()

  # Entrega concluida nesta execucao
  isConcluded <- identical(runManifest$INGEST_PHASE, "CONCLUDED")

  # Pipeline sem erro
  isPipelineOk <- is.null(pipelineResult)

  # Arquivo igual ao da ultima entrega: manifesto concluido sem carga, com a entrega de origem;
  # o no do manifesto e cancelado e os nos seguintes falham sem carregar a dependencia
  isSameFile <- isConcluded && !is.na(runManifest$ID_DI_INGEST_MANIFEST_ORIGINAL)

  # Tabela concluida: pipeline sem erro e manifesto concluido, ou arquivo igual; nos demais
  # casos o erro do pipeline prevalece, pois pode ter ocorrido depois da conclusao, na limpeza
  isComplete <- (isPipelineOk && isConcluded) || isSameFile

  ## Monta o resultado da tabela

  # Mensagem da falha: o erro do pipeline ou, sem ele, a falta de conclusao do manifesto
  failMessage <- "Entrega sem manifesto concluído; erro no relatório do targets"

  # Usa o erro do pipeline quando houver
  if(!is.null(pipelineResult)){
    failMessage <- pipelineResult
  }

  # Resultado padrao: falha
  ingestionResult <- tibble(
    TABLE_CODE = ingestionTable$TABLE_CODE,
    DATA_REFERENCIA = as.character(ingestionTable$DATA_REFERENCIA),
    LOAD_STATUS = "FAIL",
    LOADED_ROW_COUNT = NA_integer64_,
    MESSAGE = failMessage
  )

  # Tabela concluida com as linhas carregadas
  if(isComplete){
    ingestionResult$LOAD_STATUS <- "COMPLETE"
    ingestionResult$LOADED_ROW_COUNT <- as.integer64(runManifest$LOADED_ROW_COUNT)
    ingestionResult$MESSAGE <- ""
  }

  # Mensagem com a entrega de origem do arquivo
  if(isSameFile){
    ingestionResult$MESSAGE <- paste0(
      "Arquivo igual ao da entrega ",
      runManifest$ID_DI_INGEST_MANIFEST_ORIGINAL
    )
  }

  # Retorna o resultado da tabela no mes
  return(ingestionResult)
}
####
## Fim
#
