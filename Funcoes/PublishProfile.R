#' @title Gravar o perfil das colunas da entrega
#'
#' @usage
#' PublishProfile(stageExceptions, tableStructure)
#'
#' @description
#' Calcula o perfil estatístico de cada coluna da tabela de trabalho, só com as linhas
#' sem apontamento, e grava uma linha por coluna em \code{DQ_PROFILE_COLUMN}, vinculada
#' ao manifesto.
#'
#' @details
#' O tipo de perfil (\code{TEXT}, \code{NUMERIC} ou \code{DATE}) vem da família do tipo
#' Oracle de cada coluna. As estatísticas (contagens, nulos, distintos, mínimo, máximo,
#' quantis de 1\% a 99\%, média, desvio-padrão, soma, assimetria, curtose e
#' comprimentos do texto) são calculadas em uma única leitura pelo template
#' \code{duckdb_select_TABLE_COLUMN_STATS.sql}. Moda, valores mais frequentes e, nas
#' categorias de texto, a entropia de Shannon \deqn{H = -\sum_{i} p_i \log_2 p_i} e a
#' distribuição vêm de \code{duckdb_select_TABLE_VALUE_FREQUENCY.sql}. Os resultados
#' viram views temporárias e são gravados por
#' \code{duckdb_insert_DQ_PROFILE_COLUMN.sql}; a quantidade de colunas gravadas é
#' conferida.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(PublishProfile, code = FALSE), "PublishProfile")`
#'
#' @param stageExceptions \code{tibble} devolvido por
#'   \code{\link{ValidateTableStageOracle}}, com a chave da carga, o manifesto e a tabela
#'   de trabalho.
#' @param tableStructure \code{tibble} devolvido por
#'   \code{\link{ReadTableStructureOracle}}, com as colunas e os tipos no Oracle.
#'
#' @return \code{tibble} de uma linha com \code{TABLE_CODE}, \code{DATA_REFERENCIA},
#'   \code{TABLE_NAME}, \code{ID_DI_INGEST_RUN}, \code{ID_DI_INGEST_MANIFEST} e
#'   \code{PROFILE_COLUMN_COUNT}.
#'
#' @seealso \code{\link{DetectProfileDrift}}, \code{\link{PublishManifest}}
#'
#' @references
#' Abedjan, Z.; Golab, L.; Naumann, F. (2015). Profiling relational data: a survey. The
#' VLDB Journal, 24(4), 557-581. \url{https://doi.org/10.1007/s00778-015-0389-y}
#'
#' Shannon, C. E. (1948). A Mathematical Theory of Communication. Bell System Technical
#' Journal, 27(3), 379-423.
#'
#' ISO 8000-8:2015. Data quality, Part 8: Information and data quality: Concepts and
#' measuring.
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' profileColumn <- PublishProfile(
#'   stageExceptions = stageExceptions,
#'   tableStructure = tableStructure
#' )
#' }
#'
#' @export
PublishProfile <- function(stageExceptions, tableStructure){

  ## Define o tipo de perfil de cada coluna pela familia do tipo Oracle
  LoggerPipelineBlock("Define o tipo de perfil de cada coluna pela familia do tipo Oracle")

  # Colunas da tabela de destino, na ordem do Oracle
  oracleColumns <- tableStructure$COLUMNS[[1L]]

  # Tipo de perfil: TEXT, NUMERIC ou DATE
  profileKinds <- fcase(
    oracleColumns$TYPE_FAMILY == "TEXT", "TEXT",
    oracleColumns$TYPE_FAMILY == "NUMBER", "NUMERIC",
    default = "DATE"
  )

  ## Define as estatisticas e os tipos de perfil a que cada uma se aplica
  LoggerPipelineBlock("Define as estatisticas e os tipos de perfil a que cada uma se aplica")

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

  ## Calcula as estatisticas de todas as colunas em uma leitura das linhas sem apontamento
  LoggerPipelineBlock(
    "Calcula as estatisticas de todas as colunas em uma leitura das linhas sem apontamento"
  )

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
      tag_table_name = stageExceptions$TABLE_NAME,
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
      TABLE_CODE = stageExceptions$TABLE_CODE,
      DATA_REFERENCIA = stageExceptions$DATA_REFERENCIA,
      .before = 1L
    )

  ## Calcula moda, mais frequentes e, nas categorias, entropia e distribuicao das colunas de
  ## texto, em uma leitura das linhas sem apontamento
  LoggerPipelineBlock(paste(
    "Calcula moda, mais frequentes e, nas categorias, entropia e distribuicao das colunas de",
    "texto, em uma leitura das linhas sem apontamento"
  ))

  # Colunas de texto
  textColumns <- oracleColumns$COLUMN_NAME[oracleColumns$TYPE_FAMILY == "TEXT"]

  # Condicao de cada GROUPING SET: a coluna agrupada na vez
  groupingConditions <- paste0('WHEN GROUPING("', textColumns, '") = 0 THEN ', recycle0 = TRUE)

  # Frequencias vazias quando a tabela nao tem texto
  valueProfile <- tibble(
    TABLE_CODE = stageExceptions$TABLE_CODE,
    DATA_REFERENCIA = stageExceptions$DATA_REFERENCIA,
    COLUMN_NAME = character(0L),
    IS_ENUM = character(0L),
    MODE_VALUE = character(0L),
    MODE_COUNT = integer64(0L),
    TOP_VALUES = character(0L),
    ENTROPY = numeric(0L),
    CATEGORY_VALUES = character(0L)
  )

  # Com coluna de texto, calcula as frequencias
  if(length(textColumns) > 0L){
    valueProfile <- DuckdbGetQueryTemplate(
      fileTemplate = "duckdb_select_TABLE_VALUE_FREQUENCY.sql",
      tagsTemplate = list(
        tag_table_name = stageExceptions$TABLE_NAME,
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
        TABLE_CODE = stageExceptions$TABLE_CODE,
        DATA_REFERENCIA = stageExceptions$DATA_REFERENCIA,
        MODE_COUNT = as.integer64(MODE_COUNT),
        .before = 1L
      )
  }

  ## Registra as estatisticas e as frequencias no DuckDB como views temporarias
  LoggerPipelineBlock("Registra as estatisticas e as frequencias no DuckDB como views temporarias")

  # Nome das views, proprio da tabela
  profileView <- paste0(stageExceptions$TABLE_NAME, "_PROFILE")

  # Registra as estatisticas e as remove ao sair
  duckdb_register(DuckdbConnection(), paste0(profileView, "_COLUMN"), columnProfile)
  on.exit(duckdb_unregister(DuckdbConnection(), paste0(profileView, "_COLUMN")), add = TRUE)

  # Registra as frequencias e as remove ao sair
  duckdb_register(DuckdbConnection(), paste0(profileView, "_VALUE"), valueProfile)
  on.exit(duckdb_unregister(DuckdbConnection(), paste0(profileView, "_VALUE")), add = TRUE)

  ## Grava o perfil, uma linha por coluna, vinculado ao manifesto
  LoggerPipelineBlock("Grava o perfil, uma linha por coluna, vinculado ao manifesto")
  DuckdbExecuteTemplate(
    fileTemplate = "duckdb_insert_DQ_PROFILE_COLUMN.sql",
    tagsTemplate = list(
      tag_ingest_run_id = stageExceptions$ID_DI_INGEST_RUN,
      tag_manifest_id = stageExceptions$ID_DI_INGEST_MANIFEST,
      tag_profile_view = profileView
    )
  )

  ## Confere o perfil gravado
  LoggerPipelineBlock("Confere o perfil gravado")

  # Colunas do perfil gravadas para o manifesto
  profileColumnCount <- Db("DQ_PROFILE_COLUMN", exibirTabela = FALSE) |>
    filter(ID_DI_INGEST_MANIFEST == !!stageExceptions$ID_DI_INGEST_MANIFEST) |>
    count() |>
    DbPull("n") |>
    as.integer64()

  # Interrompe quando o perfil gravado nao tem uma linha por coluna da tabela
  if(profileColumnCount != nrow(columnProfile)){
    cli_abort("Perfil com {profileColumnCount} colunas; esperado {nrow(columnProfile)}.")
  }

  ## Monta o perfil gravado: chave da carga, tabela, manifesto e colunas do perfil
  LoggerPipelineBlock(
    "Monta o perfil gravado: chave da carga, tabela, manifesto e colunas do perfil"
  )
  profileColumn <- stageExceptions |>
    select(TABLE_CODE, DATA_REFERENCIA, TABLE_NAME, ID_DI_INGEST_RUN, ID_DI_INGEST_MANIFEST) |>
    mutate(PROFILE_COLUMN_COUNT = profileColumnCount)

  # Retorna o perfil gravado
  return(profileColumn)
}
####
## Fim
#
