ProfileStage <- function(enrichedStage, ingestionContext){

  ## Tipo de perfil de cada coluna do stage, derivado do tipo da coluna
  stageTags <- list(tag_stage_table = enrichedStage$STAGE_TABLE)
  stageColumns <- DuckdbGetQuery(TemplateRender(
    fileTemplate = "duckdb_describe_TABLE.sql", tagsTemplate = stageTags
  ))
  columnTypes <- stageColumns$column_type
  numericPattern <- paste0(
    "^(DECIMAL|DOUBLE|FLOAT|REAL|HUGEINT|BIGINT|INTEGER|SMALLINT|TINYINT|",
    "UHUGEINT|UBIGINT|UINTEGER|USMALLINT|UTINYINT)"
  )
  profileKinds <- ifelse(
    columnTypes == "BOOLEAN", "BOOLEAN",
    ifelse(
      grepl(numericPattern, columnTypes), "NUMERIC",
      ifelse(
        grepl("^(DATE|TIME)", columnTypes), "DATE",
        ifelse(columnTypes == "VARCHAR", "TEXT", NA_character_)
      )
    )
  )
  if(anyNA(profileKinds)){
    cli_abort(
      "Tipo sem perfil definido nas colunas {.val {stageColumns$column_name[is.na(profileKinds)]}}."
    )
  }

  ## Estatisticas calculadas em uma leitura do stage; %1$s e a coluna e PROFILE_KINDS diz a
  ## que tipos de perfil cada estatistica se aplica
  statDefinitions <- data.frame(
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
      "count(*)", "count(*) - count(%1$s)", "count(DISTINCT %1$s)",
      "left(CAST(min(%1$s) AS VARCHAR), 4000)", "left(CAST(max(%1$s) AS VARCHAR), 4000)",
      "count_if(%1$s = 0)",
      sprintf(
        "approx_quantile(%%1$s, %s)", c("0.01", "0.05", "0.10", "0.25", "0.50", "0.75", "0.90",
        "0.95", "0.99")
      ),
      "avg(%1$s)", "stddev_samp(%1$s)", "sum(%1$s)", "skewness(CAST(%1$s AS DOUBLE))",
      "kurtosis(CAST(%1$s AS DOUBLE))", "count_if(%1$s)", "count_if(NOT %1$s)",
      "count_if(trim(%1$s) = '')", "min(length(%1$s))", "max(length(%1$s))",
      "avg(length(%1$s))"
    )
  )

  ## Uma estrutura por coluna, com os mesmos campos e tipos; o que nao se aplica fica nulo
  quotedColumns <- sprintf('"%s"', gsub('"', '""', stageColumns$column_name, fixed = TRUE))
  columnStats <- vapply(seq_along(quotedColumns), function(columnIndex){
    isApplicable <- grepl(
      profileKinds[columnIndex], statDefinitions$PROFILE_KINDS, fixed = TRUE
    )
    statValues <- ifelse(
      isApplicable, sprintf(statDefinitions$STAT_EXPRESSION, quotedColumns[columnIndex]), "NULL"
    )
    sprintf(
      "{'COLUMN_NAME': '%s', %s}",
      gsub("'", "''", stageColumns$column_name[columnIndex], fixed = TRUE),
      paste(
        sprintf("'%s': CAST(%s AS %s)", statDefinitions$STAT_NAME, statValues,
                statDefinitions$STAT_TYPE),
        collapse = ", "
      )
    )
  }, character(1))
  profileData <- DuckdbGetQuery(TemplateRender(
    fileTemplate = "duckdb_select_TABLE_COLUMN_STATS.sql",
    tagsTemplate = c(stageTags, list(tag_column_stats = paste(columnStats, collapse = ",\n      ")))
  ))

  ## Frequencia de valores das colunas de texto em uma leitura do stage: moda, mais
  ## frequentes e, nas categorias, entropia e distribuicao completa
  textColumns <- quotedColumns[profileKinds == "TEXT"]
  textNames <- gsub("'", "''", stageColumns$column_name[profileKinds == "TEXT"], fixed = TRUE)
  valueFrequency <- if(length(textColumns) == 0L){
    data.frame(
      COLUMN_NAME = character(0), IS_ENUM = character(0), MODE_VALUE = character(0),
      MODE_COUNT = numeric(0), TOP_VALUES = character(0), ENTROPY = numeric(0),
      CATEGORY_VALUES = character(0)
    )
  } else {
    DuckdbGetQuery(TemplateRender(
      fileTemplate = "duckdb_select_TABLE_VALUE_FREQUENCY.sql",
      tagsTemplate = c(stageTags, list(
        tag_column_name_case = sprintf(
          "CASE %s END", paste(sprintf("WHEN GROUPING(%s) = 0 THEN '%s'", textColumns, textNames),
                               collapse = " ")
        ),
        tag_column_value_case = sprintf(
          "CASE %s END", paste(sprintf("WHEN GROUPING(%1$s) = 0 THEN %1$s", textColumns),
                               collapse = " ")
        ),
        tag_grouping_sets = paste(sprintf("(%s)", textColumns), collapse = ", "),
        tag_enum_max_distinct = ingestionContext$ENUM_MAX_DISTINCT,
        tag_top_values_n = ingestionContext$TOP_VALUES_N
      ))
    ))
  }

  ## Junta as estatisticas por coluna; coluna sem frequencia nao e categoria
  profileData <- merge(profileData, valueFrequency, by = "COLUMN_NAME", all.x = TRUE, sort = FALSE)
  profileData$COLUMN_TYPE <- columnTypes[match(profileData$COLUMN_NAME, stageColumns$column_name)]
  profileData$PROFILE_KIND <- profileKinds[match(profileData$COLUMN_NAME, stageColumns$column_name)]
  profileData$IS_ENUM <- ifelse(is.na(profileData$IS_ENUM), "N", profileData$IS_ENUM)
  if(nrow(profileData) != nrow(stageColumns)){
    cli_abort("Perfil com {nrow(profileData)} colunas; esperado {nrow(stageColumns)}.")
  }

  ## Colunas na ordem da DI_LOAD_PROFILE, uma linha por coluna do stage
  profileColumns <- c(
    "COLUMN_NAME", "COLUMN_TYPE", "PROFILE_KIND", "IS_ENUM", "ROW_COUNT", "QTD_NULL",
    "NULL_PERCENTAGE", "QTD_DISTINCT", "MIN_VALUE", "MAX_VALUE", "QTD_ZEROS", "Q01_VALUE",
    "Q05_VALUE", "Q10_VALUE", "Q25_VALUE", "Q50_VALUE", "Q75_VALUE", "Q90_VALUE", "Q95_VALUE",
    "Q99_VALUE", "AVG_VALUE", "STD_VALUE", "SUM_VALUE", "SKEWNESS_VALUE", "KURTOSIS_VALUE",
    "TUKEY_LOWER_FENCE", "TUKEY_UPPER_FENCE", "QTD_TRUE", "QTD_FALSE", "TRUE_PERCENTAGE",
    "QTD_EMPTY", "MIN_LENGTH", "MAX_LENGTH", "AVG_LENGTH", "MODE_VALUE", "MODE_COUNT",
    "TOP_VALUES", "ENTROPY", "CATEGORY_VALUES"
  )
  profileData <- profileData[order(profileData$COLUMN_NAME), profileColumns]
  rownames(profileData) <- NULL

  profileData
}
####
## Fim
#
