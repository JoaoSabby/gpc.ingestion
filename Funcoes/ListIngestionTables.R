ListIngestionTables <- function(dataReferencia, pipelineConfig){

  ## Valida a data do mes
  if(!inherits(dataReferencia, "Date") || length(dataReferencia) != 1L || is.na(dataReferencia)){
    cli_abort("{.arg dataReferencia} deve ser uma data.", call = caller_env())
  }

  ## Tabelas qualificadas no mapeamento
  ingestionTableList <- DuckdbGetQuery(
    TemplateRead(fileTemplate = "duckdb_select_DI_LOAD_MAPPING.sql")
  )
  if(nrow(ingestionTableList) == 0L){
    cli_abort("Nenhuma tabela qualificada em {.val DI_LOAD_MAPPING}.", call = caller_env())
  }

  ## ZIP de cada tabela, conforme o lote, na entrada
  ingestionTableList$DATA_REFERENCIA <- rep(dataReferencia, nrow(ingestionTableList))
  ingestionTableList$SOURCE_ZIP <- file.path(
    pipelineConfig$path_input,
    sprintf(
      pipelineConfig$zip_name_format, ingestionTableList$BATCH_NUM, format(dataReferencia, "%Y%m%d")
    )
  )

  ## Todos os ZIPs do mes precisam estar na entrada
  isMissing <- !file.exists(ingestionTableList$SOURCE_ZIP)
  missingZips <- unique(basename(ingestionTableList$SOURCE_ZIP[isMissing]))
  if(length(missingZips) > 0L){
    cli_abort(c(
      "Faltam ZIPs do mes {format(dataReferencia, '%Y-%m')} na entrada.",
      "x" = "Ausentes: {.file {missingZips}}."
    ), call = caller_env())
  }

  ingestionTableList
}
####
## Fim
#
