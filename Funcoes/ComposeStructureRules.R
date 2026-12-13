ComposeStructureRules <- function(cleanTable, sourceDataLayout, tableStructure){

  ## Classifica as colunas da tabela de destino

  # Colunas da tabela de destino com origem no txt ou na data do mes, as mesmas da view tipada
  oracleColumns <- tableStructure$COLUMNS[[1L]] |>
    filter(COLUMN_NAME %in% c(sourceDataLayout$COLUMN_NAME, "DATA_REFERENCIA"))

  # Texto de origem na view tipada
  sourceColumns <- paste0('"', oracleColumns$COLUMN_NAME, '__SOURCE"')

  # Colunas NOT NULL
  isRequired <- oracleColumns$NULLABLE == "N"

  # Colunas que passam por conversao de tipo
  isTyped <- oracleColumns$TYPE_FAMILY != "TEXT"

  # Colunas de texto com tamanho maximo
  isText <- oracleColumns$TYPE_FAMILY == "TEXT" & !is.na(oracleColumns$CHAR_LENGTH)

  # Colunas do layout que nao existem no destino
  extraColumns <- setdiff(sourceDataLayout$COLUMN_NAME, oracleColumns$COLUMN_NAME)

  ## Monta uma linha por regra; coluna extra fica na linha 0 (cabecalho)
  structureRules <- bind_rows(
    tibble(
      RULE_NAME = "FC_FIELD_COUNT",
      RULE_TYPE = "FIELD_COUNT",
      COLUMN_NAME = "",
      OBSERVED_VALUE = "FIELD_COUNT",
      VIOLATION_CONDITION = paste("FIELD_COUNT IS DISTINCT FROM", nrow(sourceDataLayout))
    ),
    tibble(
      RULE_NAME = paste0("NN_", oracleColumns$COLUMN_NAME[isRequired], recycle0 = TRUE),
      RULE_TYPE = "NOT_NULL",
      COLUMN_NAME = oracleColumns$COLUMN_NAME[isRequired],
      OBSERVED_VALUE = "NULL",
      VIOLATION_CONDITION = paste(sourceColumns[isRequired], "IS NULL", recycle0 = TRUE)
    ),
    tibble(
      RULE_NAME = paste0("DT_", oracleColumns$COLUMN_NAME[isTyped], recycle0 = TRUE),
      RULE_TYPE = "DATA_TYPE",
      COLUMN_NAME = oracleColumns$COLUMN_NAME[isTyped],
      OBSERVED_VALUE = sourceColumns[isTyped],
      VIOLATION_CONDITION = ComposeTypeConditions(oracleColumns)[isTyped]
    ),
    tibble(
      RULE_NAME = paste0("ML_", oracleColumns$COLUMN_NAME[isText], recycle0 = TRUE),
      RULE_TYPE = "MAX_LENGTH",
      COLUMN_NAME = oracleColumns$COLUMN_NAME[isText],
      OBSERVED_VALUE = sourceColumns[isText],
      VIOLATION_CONDITION = ComposeLengthConditions(oracleColumns)[isText]
    ),
    tibble(
      RULE_NAME = tableStructure$CHECKS[[1L]]$CONSTRAINT_NAME,
      RULE_TYPE = "CHECK",
      COLUMN_NAME = "",
      OBSERVED_VALUE = "NULL",
      VIOLATION_CONDITION = paste0(
        "NOT coalesce((", tableStructure$CHECKS[[1L]]$SEARCH_CONDITION, "), TRUE)",
        recycle0 = TRUE
      )
    ),
    tibble(
      RULE_NAME = rep("DR_DATA_REFERENCIA", "DATA_REFERENCIA" %in% sourceDataLayout$COLUMN_NAME),
      RULE_TYPE = "CHECK",
      COLUMN_NAME = "DATA_REFERENCIA",
      OBSERVED_VALUE = '"DATA_REFERENCIA__SOURCE"',
      VIOLATION_CONDITION = paste0(
        "\"DATA_REFERENCIA\" <> TIMESTAMP '", cleanTable$DATA_REFERENCIA, " 00:00:00'"
      )
    ),
    tibble(
      RULE_NAME = paste0("EX_", extraColumns, recycle0 = TRUE),
      RULE_TYPE = "EXTRA_COLUMN",
      COLUMN_NAME = extraColumns,
      OBSERVED_VALUE = "NULL",
      VIOLATION_CONDITION = "LINE_NUMBER = 1"
    )
  ) |>
    mutate(
      TABLE_CODE = cleanTable$TABLE_CODE,
      DATA_REFERENCIA = cleanTable$DATA_REFERENCIA,
      TABLE_NAME = cleanTable$TABLE_NAME,
      LINE_NUMBER = fifelse(RULE_TYPE == "EXTRA_COLUMN", "0", "LINE_NUMBER"),
      .before = 1L
    )

  # Retorna as regras de estrutura da tabela
  return(structureRules)
}
####
## Fim
#
