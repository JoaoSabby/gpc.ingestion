IngestTableMonth <- function(loadUnit, sourceKind, eventReason, reasonText, taskRunId,
                             pipelineConfig){

  ## Resultado base da tabela no mes
  ingestionResult <- data.frame(
    TABLE_CODE = loadUnit$TABLE_CODE,
    DATA_REFERENCIA = format(as.Date(loadUnit$DATA_REFERENCIA)),
    ID_DI_LOAD_EVENT = NA_character_,
    LOAD_STATUS = "COMPLETE",
    LOADED_ROW_COUNT = NA_real_,
    MESSAGE = ""
  )

  ## Erro de uma tabela e registrado no resultado, sem parar as outras
  tryCatch(
    {
      ## Define o evento: retoma, abre novo ou pula o mes ja carregado, refazendo a limpeza
      lastLoadEvent <- Read_DI_LOAD_EVENT(loadUnit$TABLE_CODE, loadUnit$DATA_REFERENCIA)
      loadEvent <- DefineLoadEvent(
        lastLoadEvent, loadUnit, sourceKind, eventReason, reasonText, taskRunId
      )
      if(is.null(loadEvent)){
        DropStageTables(
          c(as.list(loadUnit[c("TABLE_CODE", "TABLE_NAME", "DATA_REFERENCIA")]),
            list(ID_DI_LOAD_EVENT = lastLoadEvent$ID_DI_LOAD_EVENT)),
          pipelineConfig
        )
        ingestionResult$LOAD_STATUS <- "SKIPPED"
        ingestionResult$MESSAGE <- "Mes ja carregado"
        return(ingestionResult)
      }
      ingestionResult$ID_DI_LOAD_EVENT <- loadEvent$ID_DI_LOAD_EVENT

      ## Registra o evento novo e executa o pipeline
      if(loadEvent$IS_NEW){
        Publish_DI_LOAD_EVENT(loadEvent)
      }
      loadManifest <- RunPipeline(loadEvent, pipelineConfig)
      ingestionResult$LOADED_ROW_COUNT <- as.numeric(loadManifest$LOADED_ROW_COUNT)

      ## Remove as tabelas de trabalho e os arquivos extraidos do evento concluido
      DropStageTables(loadEvent, pipelineConfig)
      ingestionResult
    },
    error = function(ingestionError){
      ingestionResult$LOAD_STATUS <- "FAIL"
      ingestionResult$MESSAGE <- paste(conditionMessage(ingestionError), collapse = " ")
      ingestionResult
    }
  )
}
####
## Fim
#
