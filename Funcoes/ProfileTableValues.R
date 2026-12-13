ProfileTableValues <- function(enrichedTable, tableStructure){

  ## Seleciona as colunas de texto da tabela

  # Colunas da tabela de destino, na ordem do Oracle
  oracleColumns <- tableStructure$COLUMNS[[1L]]

  # Colunas de texto
  textColumns <- oracleColumns$COLUMN_NAME[oracleColumns$TYPE_FAMILY == "TEXT"]

  # Condicao de cada GROUPING SET: a coluna agrupada na vez
  groupingConditions <- paste0('WHEN GROUPING("', textColumns, '") = 0 THEN ', recycle0 = TRUE)

  # Frequencias vazias quando a tabela nao tem texto
  valueProfile <- tibble(
    TABLE_CODE = enrichedTable$TABLE_CODE,
    DATA_REFERENCIA = enrichedTable$DATA_REFERENCIA,
    COLUMN_NAME = character(0L),
    IS_ENUM = character(0L),
    MODE_VALUE = character(0L),
    MODE_COUNT = integer64(0L),
    TOP_VALUES = character(0L),
    ENTROPY = numeric(0L),
    CATEGORY_VALUES = character(0L)
  )

  # Sem coluna de texto, nao ha frequencia a calcular
  if(length(textColumns) == 0L){
    return(valueProfile)
  }

  ## Calcula moda, mais frequentes e, nas categorias, entropia e distribuicao, em uma
  ## leitura da tabela
  valueProfile <- DuckdbGetQueryTemplate(
    fileTemplate = "duckdb_select_TABLE_VALUE_FREQUENCY.sql",
    tagsTemplate = list(
      tag_table_name = enrichedTable$ENRICHED_TABLE,
      tag_column_name_case = stri_flatten(
        paste0(groupingConditions, "'", textColumns, "'"),
        collapse = " "
      ),
      tag_column_value_case = stri_flatten(
        paste0(groupingConditions, '"', textColumns, '"'),
        collapse = " "
      ),
      tag_grouping_sets = stri_flatten(paste0('("', textColumns, '")'), collapse = ", "),
      tag_enum_max_distinct = ConfigGet("enum_max_distinct"),
      tag_top_values_n = ConfigGet("top_values_n")
    )
  ) |>
    as_tibble() |>
    mutate(
      TABLE_CODE = enrichedTable$TABLE_CODE,
      DATA_REFERENCIA = enrichedTable$DATA_REFERENCIA,
      MODE_COUNT = as.integer64(MODE_COUNT),
      .before = 1L
    )

  # Retorna as frequencias, uma linha por coluna de texto
  return(valueProfile)
}
####
## Fim
#
