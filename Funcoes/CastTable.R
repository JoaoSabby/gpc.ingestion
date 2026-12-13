CastTable <- function(cleanTable, sourceDataLayout, tableStructure){

  ## Monta o texto de origem e o valor tipado de cada coluna com origem no txt

  # Colunas da tabela de destino com origem no txt ou na data do mes; as demais sao
  # acrescentadas pelo enriquecimento
  oracleColumns <- tableStructure$COLUMNS[[1L]] |>
    filter(COLUMN_NAME %in% c(sourceDataLayout$COLUMN_NAME, "DATA_REFERENCIA"))

  # Texto de origem: campo do layout ou data do mes
  sourceExpressions <- fifelse(
    oracleColumns$COLUMN_NAME %in% sourceDataLayout$COLUMN_NAME,
    paste0('"', oracleColumns$COLUMN_NAME, '"'),
    paste0("'", cleanTable$DATA_REFERENCIA, "'")
  )

  # Data e hora nos formatos ISO, dd/mm/aaaa, dd/mm/aaaa hh:mm:ss e aaaammdd
  datetimeExpressions <- paste0(
    "coalesce(TRY_CAST(", sourceExpressions, " AS TIMESTAMP), try_strptime(",
    sourceExpressions, ", ['%d/%m/%Y', '%d/%m/%Y %H:%M:%S', '%Y%m%d']))"
  )

  # Valor tipado conforme o tipo Oracle: numero com virgula decimal, BINARY_FLOAT por
  # FLOAT para manter a precisao e DATE sem fracao de segundo
  typedExpressions <- fcase(
    oracleColumns$TYPE_FAMILY == "TEXT", sourceExpressions,
    oracleColumns$DATA_TYPE == "BINARY_FLOAT",
    paste0("CAST(TRY_CAST(replace(", sourceExpressions, ", ',', '.') AS FLOAT) AS DOUBLE)"),
    oracleColumns$TYPE_FAMILY == "NUMBER",
    paste0(
      "TRY_CAST(replace(", sourceExpressions, ", ',', '.') AS ", oracleColumns$DUCKDB_TYPE, ")"
    ),
    oracleColumns$DATA_TYPE == "DATE", paste0("date_trunc('second', ", datetimeExpressions, ")"),
    default = datetimeExpressions
  )

  ## Grava a view tipada: cada coluna com o texto de origem (__SOURCE) e o valor tipado
  DuckdbExecuteTemplate(
    fileTemplate = "duckdb_create_TABLE_TYPED.sql",
    tagsTemplate = list(
      tag_table_name = cleanTable$TABLE_NAME,
      tag_column_expressions = stri_flatten(
        paste0(
          sourceExpressions, ' AS "', oracleColumns$COLUMN_NAME, '__SOURCE", ',
          typedExpressions, ' AS "', oracleColumns$COLUMN_NAME, '"'
        ),
        collapse = ",\n  "
      )
    )
  )

  ## Monta a tabela tipada

  # Nome da view tipada no catalogo qk
  typedTableName <- paste0(cleanTable$TABLE_NAME, "_TYPED")

  # Chave da carga, tabela de destino e view tipada
  typedTable <- tibble(
    TABLE_CODE = cleanTable$TABLE_CODE,
    DATA_REFERENCIA = cleanTable$DATA_REFERENCIA,
    TABLE_NAME = cleanTable$TABLE_NAME,
    TYPED_TABLE = typedTableName
  )

  # Retorna a tabela tipada
  return(typedTable)
}
####
## Fim
#
