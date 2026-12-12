CopyLoadTableOracle <- function(enrichedStage, tableConstraints){

  ## Reune a tabela de destino, suas colunas e as linhas validas

  # Tabela de destino e tabela _LOAD da troca de particao
  tableName <- enrichedStage$TABLE_NAME
  loadTableName <- paste0(tableName, "_LOAD")

  # Colunas da tabela de destino, na ordem do Oracle
  columnNames <- tableConstraints$columns$COLUMN_NAME

  # Linhas validas do stage
  validRows <- as.numeric(enrichedStage$MANIFEST$VALID_ROW_COUNT)

  ## Recria a _LOAD vazia, com colunas, compressao e subparticao da tabela final
  DuckdbOracleExecute(
    TemplateRender(
      fileTemplate = "oracle_create_TABLE_LOAD.sql",
      tagsTemplate = list(
        tag_table_name = tableName,
        tag_storage_clause = tableConstraints$storage_clause,
        tag_column_names = str_flatten(columnNames, ", ")
      )
    )
  )

  ## Copia o stage para a _LOAD em direct path
  DuckdbExecute(
    TemplateRender(
      fileTemplate = "duckdb_copy_TABLE_LOAD.sql",
      tagsTemplate = list(
        tag_table_name = tableName,
        tag_stage_table = enrichedStage$STAGE_TABLE,
        tag_column_names = str_flatten(paste0('"', columnNames, '"'), ", ")
      )
    )
  )

  ## Confere a contagem copiada

  # Linhas na _LOAD, contadas no Oracle
  nLoad <- DuckdbOracleQuery(
    TemplateRender(
      fileTemplate = "oracle_select_TABLE_LOAD_COUNT.sql",
      tagsTemplate = list(tag_table_name = tableName)
    )
  )$N_LOAD |>
    as.numeric()

  # Interrompe quando a copia diverge das linhas validas
  if(nLoad != validRows){
    cli_abort("A _LOAD tem {nLoad} linhas; esperado {validRows} (linhas validas).")
  }

  ## Cria na _LOAD a PK, as UNIQUE e os CHECK da tabela final, exigidos pela troca

  # Uma definicao por chave, com as colunas na ordem da constraint
  keyDefinitions <- tableConstraints$keys |>
    arrange(CONSTRAINT_NAME, POSITION) |>
    group_by(CONSTRAINT_NAME) |>
    summarise(
      CONSTRAINT_DEFINITION = paste0(
        fifelse(first(CONSTRAINT_TYPE) == "P", "PRIMARY KEY", "UNIQUE"),
        " (", str_flatten(COLUMN_NAME, ", "), ")"
      )
    )

  # Uma definicao por CHECK
  checkDefinitions <- tibble(
    CONSTRAINT_NAME = tableConstraints$checks$CONSTRAINT_NAME,
    CONSTRAINT_DEFINITION = paste0(
      "CHECK (", tableConstraints$checks$SEARCH_CONDITION, ")",
      recycle0 = TRUE
    )
  )

  # Chaves e CHECKs, com o sufixo _L no nome para nao colidir com a tabela final
  loadConstraints <- bind_rows(keyDefinitions, checkDefinitions) |>
    mutate(LOAD_CONSTRAINT_NAME = paste0(str_sub(CONSTRAINT_NAME, 1L, 126L), "_L"))

  # Cria cada constraint na _LOAD
  walk2(
    .x = loadConstraints$LOAD_CONSTRAINT_NAME,
    .y = loadConstraints$CONSTRAINT_DEFINITION,
    .f = function(constraintName, constraintDefinition){
      DuckdbOracleExecute(
        TemplateRender(
          fileTemplate = "oracle_alter_TABLE_LOAD_ADD_CONSTRAINT.sql",
          tagsTemplate = list(
            tag_table_name = tableName,
            tag_constraint_name = constraintName,
            tag_constraint_definition = constraintDefinition
          )
        )
      )
    }
  )

  ## Identifica o segmento da _LOAD; apos a troca, ele passa a pertencer a tabela final
  loadDataObjectId <- DuckdbOracleQuery(
    TemplateRender(
      fileTemplate = "oracle_select_TABLE_DATA_OBJECT_ID.sql",
      tagsTemplate = list(
        tag_object_name = loadTableName,
        tag_data_object_filter = "IS NOT NULL"
      )
    )
  )$MIN_DATA_OBJECT_ID

  ## Descreve a _LOAD carregada
  loadTable <- list(
    TABLE_NAME = tableName,
    LOAD_TABLE = loadTableName,
    LOAD_ROW_COUNT = nLoad,
    LOAD_DATA_OBJECT_ID = loadDataObjectId
  )

  # Retorna a descricao da _LOAD
  return(loadTable)
}
####
## Fim
#
