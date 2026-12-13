ProfileTableColumns <- function(enrichedTable, tableStructure){

  ## Define o tipo de perfil de cada coluna pela familia do tipo Oracle

  # Colunas da tabela de destino, na ordem do Oracle
  oracleColumns <- tableStructure$COLUMNS[[1L]]

  # Tipo de perfil: TEXT, NUMERIC ou DATE
  profileKinds <- fcase(
    oracleColumns$TYPE_FAMILY == "TEXT", "TEXT",
    oracleColumns$TYPE_FAMILY == "NUMBER", "NUMERIC",
    default = "DATE"
  )

  ## Define as estatisticas e os tipos de perfil a que cada uma se aplica

  # <col> e a coluna; nao ha BOOLEAN no Oracle 19, e as contagens de logicos ficam nulas
  statDefinitions <- tibble(
    STAT_NAME = c(
      "ROW_COUNT", "QTD_NULL", "QTD_DISTINCT", "MIN_VALUE", "MAX_VALUE", "QTD_ZEROS",
      "Q01_VALUE", "Q05_VALUE", "Q10_VALUE", "Q25_VALUE", "Q50_VALUE", "Q75_VALUE",
      "Q90_VALUE", "Q95_VALUE", "Q99_VALUE", "AVG_VALUE", "STD_VALUE", "SUM_VALUE",
      "SKEWNESS_VALUE", "KURTOSIS_VALUE", "QTD_TRUE", "QTD_FALSE", "QTD_EMPTY",
      "MIN_LENGTH", "MAX_LENGTH", "AVG_LENGTH"
    ),
    STAT_TYPE = c(
      "BIGINT", "BIGINT", "BIGINT", "VARCHAR", "VARCHAR", "BIGINT", rep("VARCHAR", 14L),
      "BIGINT", "BIGINT", "BIGINT", "BIGINT", "BIGINT", "DOUBLE"
    ),
    PROFILE_KINDS = c(
      rep("NUMERIC|TEXT|DATE", 5L), rep("NUMERIC", 15L), "BOOLEAN", "BOOLEAN",
      rep("TEXT", 4L)
    ),
    STAT_EXPRESSION = c(
      "count(*)", "count(*) - count(<col>)", "count(DISTINCT <col>)",
      "left(CAST(min(<col>) AS VARCHAR), 4000)", "left(CAST(max(<col>) AS VARCHAR), 4000)",
      "count_if(<col> = 0)",
      paste0(
        "approx_quantile(<col>, ",
        c("0.01", "0.05", "0.10", "0.25", "0.50", "0.75", "0.90", "0.95", "0.99"),
        ")"
      ),
      "avg(<col>)", "stddev_samp(<col>)", "sum(<col>)", "skewness(CAST(<col> AS DOUBLE))",
      "kurtosis(CAST(<col> AS DOUBLE))", "count_if(<col>)", "count_if(NOT <col>)",
      "count_if(trim(<col>) = '')", "min(length(<col>))", "max(length(<col>))",
      "avg(length(<col>))"
    )
  )

  ## Calcula as estatisticas de todas as colunas em uma leitura da tabela

  # Uma estrutura por coluna, com os mesmos campos e tipos; o que nao se aplica fica nulo
  columnStats <- map2_chr(
    .x = oracleColumns$COLUMN_NAME,
    .y = profileKinds,
    .f = function(columnName, profileKind){
      statValues <- fifelse(
        stri_detect_fixed(statDefinitions$PROFILE_KINDS, profileKind),
        stri_replace_all_fixed(
          statDefinitions$STAT_EXPRESSION,
          "<col>",
          paste0('"', columnName, '"')
        ),
        "NULL"
      )
      statFields <- paste0(
        "'", statDefinitions$STAT_NAME, "': CAST(", statValues, " AS ",
        statDefinitions$STAT_TYPE, ")"
      )
      paste0("{'COLUMN_NAME': '", columnName, "', ", stri_flatten(statFields, ", "), "}")
    }
  )

  # Estatisticas por coluna, com percentuais, limites de Tukey, tipo e tipo de perfil
  columnProfile <- DuckdbGetQueryTemplate(
    fileTemplate = "duckdb_select_TABLE_COLUMN_STATS.sql",
    tagsTemplate = list(
      tag_table_name = enrichedTable$ENRICHED_TABLE,
      tag_column_stats = stri_flatten(columnStats, collapse = ",\n      ")
    )
  ) |>
    as_tibble() |>
    left_join(
      tibble(
        COLUMN_NAME = oracleColumns$COLUMN_NAME,
        COLUMN_TYPE = oracleColumns$DUCKDB_TYPE,
        PROFILE_KIND = profileKinds
      ),
      by = "COLUMN_NAME"
    ) |>
    mutate(
      TABLE_CODE = enrichedTable$TABLE_CODE,
      DATA_REFERENCIA = enrichedTable$DATA_REFERENCIA,
      .before = 1L
    )

  # Retorna as estatisticas, uma linha por coluna da tabela
  return(columnProfile)
}
####
## Fim
#
