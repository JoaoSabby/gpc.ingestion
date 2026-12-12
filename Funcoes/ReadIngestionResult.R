ReadIngestionResult <- function(loadEvent, pipelineMessage = NULL){

  ## Le o manifesto do evento
  eventManifest <- Db("DI_LOAD_MANIFEST", exibirTabela = FALSE) |>
    filter(ID_DI_LOAD_EVENT == !!loadEvent$ID_DI_LOAD_EVENT) |>
    select(ID_DI_LOAD_MANIFEST, LOADED_ROW_COUNT) |>
    collect()

  # Evento com manifesto gravado
  hasManifest <- nrow(eventManifest) == 1L

  ## Conta o perfil vinculado ao manifesto; sem manifesto, nenhum
  nProfile <- 0
  if(hasManifest){
    nProfile <- Db("DI_LOAD_PROFILE", exibirTabela = FALSE) |>
      filter(ID_DI_LOAD_MANIFEST == !!eventManifest$ID_DI_LOAD_MANIFEST) |>
      count() |>
      pull(n) |>
      as.numeric()
  }

  # Evento concluido: manifesto e perfil gravados
  isComplete <- hasManifest && nProfile > 0

  ## Monta o resultado do evento

  # Mensagem da falha: o erro do pipeline ou, sem ele, a falta de manifesto e perfil
  failMessage <- "Evento sem manifesto e perfil; erro no relatório do targets"

  # Usa o erro do pipeline quando houver
  if(!is.null(pipelineMessage)){
    failMessage <- pipelineMessage
  }

  # Resultado padrao: falha
  ingestionResult <- tibble(
    TABLE_CODE = loadEvent$TABLE_CODE,
    DATA_REFERENCIA = as.character(loadEvent$DATA_REFERENCIA),
    ID_DI_LOAD_EVENT = loadEvent$ID_DI_LOAD_EVENT,
    LOAD_STATUS = "FAIL",
    LOADED_ROW_COUNT = NA_real_,
    MESSAGE = failMessage
  )

  # Evento concluido com as linhas carregadas
  if(isComplete){
    ingestionResult$LOAD_STATUS <- "COMPLETE"
    ingestionResult$LOADED_ROW_COUNT <- as.numeric(eventManifest$LOADED_ROW_COUNT)
    ingestionResult$MESSAGE <- ""
  }

  # Retorna o resultado da tabela no mes
  return(ingestionResult)
}
####
## Fim
#
