ProfileStage <- function(enrichedStage, ingestionContext){

  ## Colunas numericas do stage, que recebem tambem a soma
  stageColumns <- DuckdbGetQuery(TemplateRender(
    fileTemplate = "duckdb_describe_TABLE.sql",
    tagsTemplate = list(tag_stage_table = enrichedStage$STAGE_TABLE)
  ))
  isNumeric <- grepl(
    "^(DECIMAL|DOUBLE|FLOAT|INTEGER|BIGINT|SMALLINT|TINYINT|HUGEINT)", stageColumns$column_type
  )
  numericColumns <- stageColumns$column_name[isNumeric]
  columnSums <- if(length(numericColumns) == 0L){
    character(0)
  } else {
    unlist(DuckdbGetQuery(TemplateRender(
      fileTemplate = "duckdb_select_TABLE_SUM.sql",
      tagsTemplate = list(
        tag_stage_table = enrichedStage$STAGE_TABLE,
        tag_sum_expressions = paste(
          sprintf('CAST(sum("%1$s") AS VARCHAR) AS "%1$s"', numericColumns), collapse = ", "
        )
      )
    ))[1L, , drop = FALSE])
  }

  ## Somas como lista de valores literais, para evitar duas leituras do stage na mesma consulta
  sumValues <- if(length(columnSums) == 0L){
    "SELECT CAST(NULL AS VARCHAR) AS COLUMN_NAME, CAST(NULL AS VARCHAR) AS SUM_VALUE WHERE FALSE"
  } else {
    sprintf(
      "SELECT * FROM (VALUES %s) AS v(COLUMN_NAME, SUM_VALUE)",
      paste(
        sprintf(
          "('%s', %s)", names(columnSums),
          ifelse(is.na(columnSums), "CAST(NULL AS VARCHAR)", sprintf("'%s'", columnSums))
        ),
        collapse = ", "
      )
    )
  }

  ## Estatisticas descritivas por coluna do lote; o SUMMARIZE le o stage mais de uma vez,
  ## o que o dk recusa em CTAS, por isso o perfil fica no catalogo im
  profileTable <- sprintf("%s_PROFILE", enrichedStage$TABLE_NAME)
  DuckdbExecute(TemplateRender(
    fileTemplate = "duckdb_create_TABLE_PROFILE.sql",
    tagsTemplate = list(
      tag_table_name = enrichedStage$TABLE_NAME,
      tag_stage_table = enrichedStage$STAGE_TABLE,
      tag_sum_values = sumValues
    )
  ))

  list(
    TABLE_NAME = enrichedStage$TABLE_NAME,
    PROFILE_TABLE = profileTable,
    COLUMN_COUNT = nrow(stageColumns)
  )
}
####
## Fim
#
