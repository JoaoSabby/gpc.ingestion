ValidateTableStructure <- function(typedTable, structureRules){

  ## Grava as nao conformidades no qk, em uma unica leitura da view tipada
  DuckdbExecuteTemplate(
    fileTemplate = "duckdb_create_TABLE_AUDIT.sql",
    tagsTemplate = list(
      tag_table_name = typedTable$TABLE_NAME,
      tag_rule_expressions = stri_flatten(
        TemplateRender(
          fileTemplate = "duckdb_select_TABLE_AUDIT_RULE.sql",
          tagsTemplate = list(
            tag_line_number = structureRules$LINE_NUMBER,
            tag_constraint_name = structureRules$RULE_NAME,
            tag_constraint_type = structureRules$RULE_TYPE,
            tag_column_name = structureRules$COLUMN_NAME,
            tag_observed_value = structureRules$OBSERVED_VALUE,
            tag_violation_condition = structureRules$VIOLATION_CONDITION
          )
        ),
        collapse = ",\n    "
      )
    )
  )

  ## Grava a auditoria da tabela no mes no Oracle, vinculada a execucao
  DuckdbExecuteTemplate(
    fileTemplate = "duckdb_insert_DI_INGEST_AUDIT.sql",
    tagsTemplate = list(
      tag_ingest_run_id = ConfigGet("ingest_run_id"),
      tag_table_code = typedTable$TABLE_CODE,
      tag_data_referencia = typedTable$DATA_REFERENCIA,
      tag_table_name = typedTable$TABLE_NAME
    )
  )

  ## Reprova a carga quando o arquivo traz coluna fora da tabela de destino

  # Colunas do arquivo que nao existem no destino
  extraColumns <- structureRules$COLUMN_NAME[structureRules$RULE_TYPE == "EXTRA_COLUMN"]

  # Interrompe quando o arquivo traz coluna nova
  if(length(extraColumns) > 0L){
    cli_abort("Arquivo com coluna fora da tabela de destino: {.val {extraColumns}}.")
  }

  ## Monta a tabela auditada

  # Linhas do arquivo com ao menos uma nao conformidade
  rejectedRowCount <- tbl(
    DuckdbConnection(),
    I(paste0("qk.main.", typedTable$TABLE_NAME, "_AUDIT"))
  ) |>
    filter(LINE_NUMBER > 0L) |>
    summarise(REJECTED_ROW_COUNT = n_distinct(LINE_NUMBER)) |>
    pull(REJECTED_ROW_COUNT) |>
    as.integer64()

  # Chave da carga, tabela de destino e linhas rejeitadas
  auditTable <- tibble(
    TABLE_CODE = typedTable$TABLE_CODE,
    DATA_REFERENCIA = typedTable$DATA_REFERENCIA,
    TABLE_NAME = typedTable$TABLE_NAME,
    REJECTED_ROW_COUNT = rejectedRowCount
  )

  # Retorna a tabela auditada
  return(auditTable)
}
####
## Fim
#
