ReadIngestionResult <- function(ingestionTable, pipelineResult = NULL){

  ## Le o manifesto da tabela no mes gravado nesta execucao
  runManifest <- Db("DI_INGEST_MANIFEST", exibirTabela = FALSE) |>
    filter(
      ID_DI_INGEST_RUN == !!ConfigGet("ingest_run_id"),
      TABLE_CODE == !!ingestionTable$TABLE_CODE
    ) |>
    select(ID_DI_INGEST_MANIFEST, LOADED_ROW_COUNT) |>
    collect()

  # Tabela com manifesto gravado
  hasManifest <- nrow(runManifest) == 1L

  ## Conta o perfil vinculado ao manifesto

  # Sem manifesto, nenhuma coluna de perfil
  profileCount <- as.integer64(0L)

  # Com manifesto, conta as colunas do perfil gravadas
  if(hasManifest){
    profileCount <- Db("DQ_PROFILE_COLUMN", exibirTabela = FALSE) |>
      filter(
        ID_DI_INGEST_RUN == !!ConfigGet("ingest_run_id"),
        ID_DI_INGEST_MANIFEST == !!runManifest$ID_DI_INGEST_MANIFEST
      ) |>
      count() |>
      pull(n) |>
      as.integer64()
  }

  # Pipeline sem erro
  isPipelineOk <- is.null(pipelineResult)

  # Tabela concluida: pipeline sem erro, manifesto e perfil gravados; o erro do pipeline
  # prevalece, pois pode ter ocorrido depois do perfil, na limpeza
  isComplete <- isPipelineOk && hasManifest && (profileCount > 0L)

  ## Monta o resultado da tabela

  # Mensagem da falha: o erro do pipeline ou, sem ele, a falta de manifesto e perfil
  failMessage <- "Tabela sem manifesto e perfil; erro no relatório do targets"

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

  # Retorna o resultado da tabela no mes
  return(ingestionResult)
}
####
## Fim
#
