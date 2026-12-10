CopyLoadTableOracle <- function(enrichedStage, tableConstraints){

  ## Tags comuns da tabela e de suas colunas
  tableName <- enrichedStage$TABLE_NAME
  columnNames <- tableConstraints$columns$COLUMN_NAME
  validRows <- as.numeric(enrichedStage$MANIFEST$VALID_ROW_COUNT)

  ## Recria a _LOAD vazia, com colunas, compressao e subparticao da tabela final
  DuckdbOracleExecute(TemplateRender(
    fileTemplate = "oracle_create_TABLE_LOAD.sql",
    tagsTemplate = list(
      tag_table_name = tableName,
      tag_storage_clause = tableConstraints$storage_clause,
      tag_column_names = paste(columnNames, collapse = ", ")
    )
  ))

  ## Copia o stage em direct path
  DuckdbExecute(TemplateRender(
    fileTemplate = "duckdb_copy_TABLE_LOAD.sql",
    tagsTemplate = list(
      tag_table_name = tableName,
      tag_stage_table = enrichedStage$STAGE_TABLE,
      tag_column_names = paste(sprintf('"%s"', columnNames), collapse = ", ")
    )
  ))

  ## Confere a contagem copiada
  nLoad <- as.numeric(DuckdbOracleQuery(TemplateRender(
    fileTemplate = "oracle_select_TABLE_LOAD_COUNT.sql",
    tagsTemplate = list(tag_table_name = tableName)
  ))$N_LOAD)
  if(nLoad != validRows){
    cli_abort("A _LOAD tem {nLoad} linhas; esperado {validRows} (linhas validas).")
  }

  ## PK, UNIQUE e CHECK iguais aos da tabela final, exigidos pela troca de particao
  tableKeys <- tableConstraints$keys
  keyNames <- unique(tableKeys$CONSTRAINT_NAME)
  keyDefinitions <- vapply(keyNames, function(keyName){
    keyRows <- tableKeys[tableKeys$CONSTRAINT_NAME == keyName, , drop = FALSE]
    sprintf(
      "%s (%s)",
      if(keyRows$CONSTRAINT_TYPE[1L] == "P") "PRIMARY KEY" else "UNIQUE",
      paste(keyRows$COLUMN_NAME[order(keyRows$POSITION)], collapse = ", ")
    )
  }, character(1))
  constraintNames <- c(keyNames, tableConstraints$checks$CONSTRAINT_NAME)
  constraintDefinitions <- c(
    keyDefinitions, sprintf("CHECK (%s)", tableConstraints$checks$SEARCH_CONDITION)
  )
  invisible(Map(function(constraintName, constraintDefinition){
    DuckdbOracleExecute(TemplateRender(
      fileTemplate = "oracle_alter_TABLE_LOAD_ADD_CONSTRAINT.sql",
      tagsTemplate = list(
        tag_table_name = tableName,
        tag_constraint_name = sprintf("%s_L", substr(constraintName, 1L, 126L)),
        tag_constraint_definition = constraintDefinition
      )
    ))
  }, constraintNames, constraintDefinitions))

  ## Segmento da _LOAD com o lote novo; apos a troca, ele passa a pertencer a tabela final
  loadDataObjectId <- as.numeric(DuckdbOracleQuery(TemplateRender(
    fileTemplate = "oracle_select_TABLE_DATA_OBJECT_ID.sql",
    tagsTemplate = list(
      tag_object_name = sprintf("%s_LOAD", tableName),
      tag_data_object_filter = "IS NOT NULL"
    )
  ))$MIN_DATA_OBJECT_ID)

  list(
    TABLE_NAME = tableName,
    LOAD_TABLE = sprintf("%s_LOAD", tableName),
    LOAD_ROW_COUNT = nLoad,
    LOAD_DATA_OBJECT_ID = loadDataObjectId
  )
}
####
## Fim
#
