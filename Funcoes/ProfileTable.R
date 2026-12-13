ProfileTable <- function(enrichedTable){

  ## Define o tipo de perfil de cada coluna da tabela

  # Tag comum as consultas da tabela
  stageTags <- list(tag_stage_table = enrichedTable$STAGE_TABLE)

  # Nome e tipo de cada coluna da tabela
  stageColumns <- DuckdbGetQueryTemplate(
    fileTemplate = "duckdb_describe_TABLE.sql",
    tagsTemplate = stageTags
  )

  # Tipos das colunas da tabela
  columnTypes <- stageColumns$column_type

  # Tipos numericos do motor de processamento
  numericPattern <- paste0(
    "^(DECIMAL|DOUBLE|FLOAT|REAL|HUGEINT|BIGINT|INTEGER|SMALLINT|TINYINT|",
    "UHUGEINT|UBIGINT|UINTEGER|USMALLINT|UTINYINT)"
  )

  # Tipo de perfil derivado do tipo da coluna; ausente quando o tipo nao tem perfil
  profileKinds <- fcase(
    columnTypes == "BOOLEAN", "BOOLEAN",
    str_detect(columnTypes, numericPattern), "NUMERIC",
    str_detect(columnTypes, "^(DATE|TIME)"), "DATE",
    columnTypes == "VARCHAR", "TEXT",
    default = NA_character_
  )

  # Colunas sem tipo de perfil definido
  unprofiledColumns <- stageColumns$column_name[is.na(profileKinds)]

  # Interrompe quando ha coluna sem tipo de perfil
  if(length(unprofiledColumns) > 0L){
    cli_abort("Tipo sem perfil definido nas colunas {.val {unprofiledColumns}}.")
  }

  ## Define as estatisticas calculadas em uma leitura da tabela

  # <col> e a coluna; PROFILE_KINDS diz a que tipos de perfil cada estatistica se aplica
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
      rep("NUMERIC|BOOLEAN|TEXT|DATE", 5L), rep("NUMERIC", 15L), "BOOLEAN", "BOOLEAN",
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

  # Nome de cada coluna como identificador entre aspas duplas
  quotedColumns <- paste0('"', str_replace_all(stageColumns$column_name, fixed('"'), '""'), '"')

  # Nome de cada coluna como literal entre aspas simples
  literalNames <- str_replace_all(stageColumns$column_name, fixed("'"), "''")

  # Uma estrutura por coluna, com os mesmos campos e tipos; o que nao se aplica fica nulo
  columnStats <- pmap_chr(
    .l = list(quotedColumns, literalNames, profileKinds),
    .f = function(quotedColumn, literalName, profileKind){
      isApplicable <- str_detect(statDefinitions$PROFILE_KINDS, fixed(profileKind))
      statValues <- fifelse(
        isApplicable,
        str_replace_all(statDefinitions$STAT_EXPRESSION, fixed("<col>"), quotedColumn),
        "NULL"
      )
      statFields <- paste0(
        "'", statDefinitions$STAT_NAME, "': CAST(", statValues, " AS ",
        statDefinitions$STAT_TYPE, ")"
      )
      paste0("{'COLUMN_NAME': '", literalName, "', ", str_flatten(statFields, ", "), "}")
    }
  )

  # Estatisticas por coluna, com percentuais e limites de Tukey
  columnProfile <- DuckdbGetQueryTemplate(
    fileTemplate = "duckdb_select_TABLE_COLUMN_STATS.sql",
    tagsTemplate = c(
      stageTags,
      list(tag_column_stats = str_flatten(columnStats, ",\n      "))
    )
  ) |>
    as_tibble()

  ## Calcula a frequencia de valores das colunas de texto em uma leitura da tabela

  # Colunas de texto
  isText <- profileKinds == "TEXT"

  # Nome de cada coluna agrupada, conforme o GROUPING SET ativo
  columnNameCase <- paste0(
    "CASE ",
    str_flatten(paste0("WHEN GROUPING(", quotedColumns[isText], ") = 0 THEN '",
      literalNames[isText], "'", recycle0 = TRUE), " "),
    " END"
  )

  # Valor de cada coluna agrupada, conforme o GROUPING SET ativo
  columnValueCase <- paste0(
    "CASE ",
    str_flatten(paste0("WHEN GROUPING(", quotedColumns[isText], ") = 0 THEN ",
      quotedColumns[isText], recycle0 = TRUE), " "),
    " END"
  )

  # Moda, mais frequentes e, nas categorias, entropia e distribuicao; vazio sem texto
  valueFrequency <- tibble(
    COLUMN_NAME = character(0),
    IS_ENUM = character(0),
    MODE_VALUE = character(0),
    MODE_COUNT = numeric(0),
    TOP_VALUES = character(0),
    ENTROPY = numeric(0),
    CATEGORY_VALUES = character(0)
  )

  # Com colunas de texto, calcula as frequencias em uma leitura da tabela
  if(any(isText)){
    valueFrequency <- DuckdbGetQueryTemplate(
      fileTemplate = "duckdb_select_TABLE_VALUE_FREQUENCY.sql",
      tagsTemplate = c(
        stageTags,
        list(
          tag_column_name_case = columnNameCase,
          tag_column_value_case = columnValueCase,
          tag_grouping_sets = str_flatten(paste0("(", quotedColumns[isText], ")"), ", "),
          tag_enum_max_distinct = ConfigGet("enum_max_distinct"),
          tag_top_values_n = ConfigGet("top_values_n")
        )
      )
    ) |>
      as_tibble()
  }

  ## Junta estatisticas e frequencias, uma linha por coluna da tabela

  # Tipo da coluna e tipo de perfil de cada coluna da tabela
  columnKinds <- tibble(
    COLUMN_NAME = stageColumns$column_name,
    COLUMN_TYPE = columnTypes,
    PROFILE_KIND = profileKinds
  )

  # Coluna sem frequencia nao e categoria
  tableProfile <- columnProfile |>
    left_join(valueFrequency, by = "COLUMN_NAME") |>
    left_join(columnKinds, by = "COLUMN_NAME") |>
    mutate(IS_ENUM = coalesce(IS_ENUM, "N"))

  # Colunas do perfil
  profileColumns <- nrow(tableProfile)

  # Colunas da tabela
  stageColumnCount <- nrow(stageColumns)

  # Interrompe quando o perfil nao tem uma linha por coluna da tabela
  if(profileColumns != stageColumnCount){
    cli_abort("Perfil com {profileColumns} colunas; esperado {stageColumnCount}.")
  }

  ## Ordena as colunas como na DQ_PROFILE_COLUMN
  tableProfile <- tableProfile |>
    select(
      COLUMN_NAME, COLUMN_TYPE, PROFILE_KIND, IS_ENUM, ROW_COUNT, QTD_NULL,
      NULL_PERCENTAGE, QTD_DISTINCT, MIN_VALUE, MAX_VALUE, QTD_ZEROS, Q01_VALUE,
      Q05_VALUE, Q10_VALUE, Q25_VALUE, Q50_VALUE, Q75_VALUE, Q90_VALUE, Q95_VALUE,
      Q99_VALUE, AVG_VALUE, STD_VALUE, SUM_VALUE, SKEWNESS_VALUE, KURTOSIS_VALUE,
      TUKEY_LOWER_FENCE, TUKEY_UPPER_FENCE, QTD_TRUE, QTD_FALSE, TRUE_PERCENTAGE,
      QTD_EMPTY, MIN_LENGTH, MAX_LENGTH, AVG_LENGTH, MODE_VALUE, MODE_COUNT,
      TOP_VALUES, ENTROPY, CATEGORY_VALUES
    ) |>
    arrange(COLUMN_NAME)

  # Retorna o perfil da tabela, uma linha por coluna
  return(tableProfile)
}
####
## Fim
#
