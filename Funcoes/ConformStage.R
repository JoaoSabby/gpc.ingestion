ConformStage <- function(validStage, validBatch, tableConstraints){

  ## Grava as linhas sem ERROR, com as colunas na ordem do Oracle
  tableName <- validStage$TABLE_NAME
  DuckdbExecute(TemplateRender(
    fileTemplate = "duckdb_create_TABLE_CONFORMED.sql",
    tagsTemplate = list(
      tag_table_name = tableName,
      tag_column_names = paste(
        sprintf('"%s"', tableConstraints$columns$COLUMN_NAME), collapse = ", "
      )
    )
  ))

  ## R2: lidas = validas + rejeitadas, com contagem independente da tabela conformada
  conformedTable <- sprintf("%s_CONFORMED", tableName)
  nConformed <- as.numeric(DuckdbGetQuery(TemplateRender(
    fileTemplate = "duckdb_select_TABLE_COUNT.sql",
    tagsTemplate = list(tag_stage_table = conformedTable)
  ))$N_ROWS)
  if(nConformed != validBatch$VALID_ROW_COUNT){
    cli_abort(c(
      "R2: tabela conformada com {nConformed} linhas; esperado {validBatch$VALID_ROW_COUNT}.",
      "i" = paste(
        "Lidas {validStage$MANIFEST$TOTAL_ROW_COUNT},",
        "rejeitadas {validStage$MANIFEST$REJECTED_ROW_COUNT}."
      )
    ))
  }

  ## Mesmo stage, agora apontando para a tabela conformada
  validStage$STAGE_TABLE <- conformedTable
  validStage$MANIFEST$VALID_ROW_COUNT <- nConformed
  validStage
}
####
## Fim
#
