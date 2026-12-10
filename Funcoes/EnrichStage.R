EnrichStage <- function(conformedStage, tableConstraints, ingestionContext){

  ## Sem funcao de enriquecimento da tabela, o stage segue como esta
  enrichFunction <- sprintf("EnrichStage_%s", conformedStage$TABLE_NAME)
  if(!exists(enrichFunction, mode = "function")){
    return(conformedStage)
  }

  ## Enriquecimento proprio da tabela, que devolve o stage com a nova tabela
  enrichedStage <- do.call(enrichFunction, list(
    conformedStage = conformedStage,
    tableConstraints = tableConstraints,
    ingestionContext = ingestionContext
  ))

  ## O enriquecimento nao muda a quantidade de linhas
  nEnriched <- as.numeric(DuckdbGetQuery(TemplateRender(
    fileTemplate = "duckdb_select_TABLE_COUNT.sql",
    tagsTemplate = list(tag_stage_table = enrichedStage$STAGE_TABLE)
  ))$N_ROWS)
  if(nEnriched != conformedStage$MANIFEST$VALID_ROW_COUNT){
    cli_abort("{.fn {enrichFunction}} mudou a quantidade de linhas: {nEnriched}.")
  }

  ## Colunas preenchidas respeitam NOT NULL e tamanho maximo do Oracle
  oracleColumns <- tableConstraints$columns
  violationConditions <- c(
    sprintf('"%s" IS NULL', oracleColumns$COLUMN_NAME[oracleColumns$NULLABLE == "N"]),
    sprintf(
      'length(CAST("%s" AS VARCHAR)) > %d',
      oracleColumns$COLUMN_NAME[oracleColumns$TYPE_FAMILY == "TEXT"],
      as.integer(oracleColumns$CHAR_LENGTH[oracleColumns$TYPE_FAMILY == "TEXT"])
    )
  )
  if(length(violationConditions) > 0L){
    nViolation <- as.numeric(DuckdbGetQuery(TemplateRender(
      fileTemplate = "duckdb_select_TABLE_VIOLATION_COUNT.sql",
      tagsTemplate = list(
        tag_stage_table = enrichedStage$STAGE_TABLE,
        tag_violation_condition = paste(violationConditions, collapse = " OR ")
      )
    ))$N_VIOLATION)
    if(nViolation > 0){
      cli_abort("{.fn {enrichFunction}} gerou {nViolation} linhas fora das restricoes da tabela.")
    }
  }

  enrichedStage
}
####
## Fim
#
