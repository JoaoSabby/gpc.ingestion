CopyStageTableOracle <- function(enrichedStage, tableConstraints){

  ## Reune a tabela de destino, suas colunas e as linhas validas

  # Tabela de destino
  tableName <- enrichedStage$TABLE_NAME

  # Colunas da tabela de destino, na ordem do Oracle
  columnNames <- tableConstraints$COLUMNS[[1L]]$COLUMN_NAME

  # Linhas validas do stage
  validRows <- as.numeric(enrichedStage$VALID_ROW_COUNT)

  ## Recria a _STAGE vazia no Oracle, com as colunas da tabela oficial
  DuckdbOracleExecute(
    TemplateRender(
      fileTemplate = "oracle_create_TABLE_STAGE.sql",
      tagsTemplate = list(
        tag_table_name   = tableName,
        tag_column_names = str_flatten(columnNames, ", ")
      )
    )
  )

  ## Copia o stage final para a _STAGE em direct path
  DuckdbExecuteTemplate(
    fileTemplate = "duckdb_copy_TABLE_STAGE.sql",
    tagsTemplate = list(
      tag_table_name   = tableName,
      tag_stage_table  = enrichedStage$STAGE_TABLE,
      tag_column_names = str_flatten(paste0('"', columnNames, '"'), ", ")
    )
  )

  ## Confere a contagem copiada

  # Linhas na _STAGE, contadas no Oracle
  stageRows <- DuckdbOracleQuery(
    TemplateRender(
      fileTemplate = "oracle_select_TABLE_STAGE_COUNT.sql",
      tagsTemplate = list(tag_table_name = tableName)
    )
  )$N_STAGE |>
    as.numeric()

  # Interrompe quando a copia diverge das linhas validas
  if(stageRows != validRows){
    cli_abort("A _STAGE tem {stageRows} linhas; esperado {validRows} (linhas válidas).")
  }

  ## Descreve a _STAGE carregada
  stageTableOracle <- tibble(
    TABLE_NAME      = tableName,
    COLUMN_NAMES    = list(columnNames),
    STAGE_ROW_COUNT = stageRows
  )

  # Retorna a descricao da _STAGE
  return(stageTableOracle)
}
####
## Fim
#
