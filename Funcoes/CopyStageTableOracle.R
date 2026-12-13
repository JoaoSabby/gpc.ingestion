CopyStageTableOracle <- function(enrichedTable, tableStructure){

  ## Recria a _STAGE vazia no Oracle, com as colunas da tabela oficial
  DuckdbOracleExecute(
    TemplateRender(
      fileTemplate = "oracle_create_TABLE_STAGE.sql",
      tagsTemplate = list(
        tag_table_name = enrichedTable$TABLE_NAME,
        tag_column_names = stri_flatten(tableStructure$COLUMNS[[1L]]$COLUMN_NAME, collapse = ", ")
      )
    )
  )

  ## Copia a tabela final para a _STAGE em direct path
  DuckdbExecuteTemplate(
    fileTemplate = "duckdb_copy_TABLE_STAGE.sql",
    tagsTemplate = list(
      tag_table_name = enrichedTable$TABLE_NAME,
      tag_enriched_table = enrichedTable$ENRICHED_TABLE,
      tag_column_names = stri_flatten(
        paste0('"', tableStructure$COLUMNS[[1L]]$COLUMN_NAME, '"'),
        collapse = ", "
      )
    )
  )

  ## Confere as linhas copiadas com as da tabela final

  # Linhas na _STAGE, contadas no Oracle
  stageRowCount <- DuckdbOracleQuery(
    TemplateRender(
      fileTemplate = "oracle_select_TABLE_STAGE_COUNT.sql",
      tagsTemplate = list(
        tag_table_name = enrichedTable$TABLE_NAME
      )
    )
  )$N_STAGE |>
    as.integer64()

  # Interrompe quando a copia diverge da tabela final
  if(stageRowCount != enrichedTable$ENRICHED_ROW_COUNT){
    cli_abort("A _STAGE tem {stageRowCount} linhas; esperado {enrichedTable$ENRICHED_ROW_COUNT}.")
  }

  ## Monta a _STAGE carregada: chave da carga, tabela de destino e linhas copiadas
  stageTableOracle <- tibble(
    TABLE_CODE = enrichedTable$TABLE_CODE,
    DATA_REFERENCIA = enrichedTable$DATA_REFERENCIA,
    TABLE_NAME = enrichedTable$TABLE_NAME,
    STAGE_ROW_COUNT = stageRowCount
  )

  # Retorna a _STAGE carregada
  return(stageTableOracle)
}
####
## Fim
#
