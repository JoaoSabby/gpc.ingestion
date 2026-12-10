RunPipeline <- function(loadEvent, pipelineConfig){

  ## Contexto e store do evento
  contextFile <- ConfigureLoadEvent(loadEvent, pipelineConfig)

  ## Executa o pipeline de uma tabela em um mes no store do evento
  previousContextFile <- Sys.getenv("INGESTION_CONTEXT_FILE", unset = NA)
  Sys.setenv(INGESTION_CONTEXT_FILE = contextFile)
  on.exit(
    if(is.na(previousContextFile)){
      Sys.unsetenv("INGESTION_CONTEXT_FILE")
    } else {
      Sys.setenv(INGESTION_CONTEXT_FILE = previousContextFile)
    },
    add = TRUE
  )
  tar_make(
    script = "_targets.R",
    store = file.path(dirname(contextFile), "_targets"),
    reporter = "timestamp"
  )

  ## O pipeline so termina com o manifesto do evento gravado
  loadManifest <- DuckdbOracleQuery(TemplateRender(
    fileTemplate = "oracle_select_DI_LOAD_MANIFEST_EVENT.sql",
    tagsTemplate = list(tag_event_id = loadEvent$ID_DI_LOAD_EVENT)
  ))
  if(nrow(loadManifest) != 1L){
    cli_abort(
      "O evento {.val {loadEvent$ID_DI_LOAD_EVENT}} terminou sem manifesto.",
      call = caller_env()
    )
  }

  loadManifest
}
####
## Fim
#
