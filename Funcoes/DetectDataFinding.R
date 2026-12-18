#' @title Detectar os apontamentos da leitura e da conversão
#'
#' @usage
#' DetectDataFinding(dataType, columnMapping)
#'
#' @description
#' Primeiro nó da fase Validation. Cria a tabela longa de apontamentos
#' `dk.INGESTION.<TABELA>_FINDING`, com uma linha por apontamento (`LINE_NUMBER`, `RULE`,
#' `COLUMN_NAME` e `OBSERVED_VALUE`), a partir da tabela de leitura.
#'
#' @details
#' Regras, todas pelo layout do TXT e pelo mapeamento:
#'
#' - **FIELD_COUNT**: quantidade de campos diferente do layout; a linha foi rejeitada na
#'   leitura e só tem esse apontamento.
#' - **CONVERSION**: valor não nulo que não converte no tipo do layout, número com casas
#'   decimais não nulas além da escala, ou fração de segundo não nula além do sexto dígito.
#' - **ENCODING**: texto tratado com caractere de substituição (U+FFFD) ou `?` entre letras
#'   no texto bruto, sinal de erro de codificação.
#'
#' Toda linha com apontamento sai da carga, vai para a `DI_INGEST_AUDIT` e conta no limite
#' de rejeitadas. As regras seguintes (`DATA_REFERENCIA`, `DUPLICATE_KEY` e as constraints da
#' `_STAGE`) acrescentam linhas à mesma tabela por `INSERT`. Os nós que escrevem nela rodam
#' em sequência.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(DetectDataFinding, code = FALSE), "DetectDataFinding")`
#'
#' @param dataType `tibble` devolvido por \code{\link{CastDataType}}.
#' @param columnMapping `tibble` devolvido por \code{\link{ComposeColumnMapping}}.
#'
#' @return `dataType` acrescido de `FINDING_ROW_COUNT` (`integer64`, linhas com
#'   apontamento).
#'
#' @seealso \code{\link{CheckSourceDate}}, \code{\link{ValidateTableBatch}},
#'   \code{\link{PublishAudit}}
#'
#' @references
#' ISO 8000-8:2015. Data quality, Part 8: Information and data quality: Concepts and
#' measuring.
#'
#' The Unicode Consortium. The Unicode Standard, Specials (U+FFFD REPLACEMENT CHARACTER).
#' \url{https://www.unicode.org/charts/PDF/UFFF0.pdf}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' dataFinding <- DetectDataFinding(
#'   dataType = dataType,
#'   columnMapping = columnMapping
#' )
#' }
#'
#' @export
DetectDataFinding <- function(dataType, columnMapping){

  ## Monta a referencia de cada coluna lida e o texto sem controles nem espacos nas pontas
  LoggerPipelineBlock("Monta a referencia de cada coluna lida e o texto sem controles nem espacos nas pontas")

  # Coluna lida entre aspas
  columnQuoted <- paste0('"', columnMapping$COLUMN_NAME, '"')

  # Texto sem caracteres de controle e sem espacos nas pontas; vazio vira nulo
  trimmedSources <- paste0(
    "nullif(trim(regexp_replace(",
    columnQuoted,
    ", '[[:cntrl:]]', '', 'g')), '')"
  )

  # Data e hora com a fracao de segundo cortada em seis digitos (microssegundos)
  datetimeSources <- paste0(
    "regexp_replace(",
    trimmedSources,
    r"(, '([.,][0-9]{6})[0-9]+', '\1'))"
  )

  ## Monta a condicao de apontamento de cada coluna
  LoggerPipelineBlock("Monta a condicao de apontamento de cada coluna")

  # Tipo do motor de cada coluna
  duckdbTypes <- columnMapping$DUCKDB_TYPE

  # Formato da data no layout, no padrao do strptime
  dateFormats <- columnMapping$TXT_FORMAT

  # Codificacao no texto tratado; texto da coluna HASH sem apontamento; conversao e escala nos demais tipos
  findingConditions <- fcase(
    columnMapping$IS_TEXT_CLEANSED,
    paste0(
      "contains(", columnQuoted, ", chr(65533)) OR regexp_matches(", columnQuoted,
      ", '[[:alpha:]][?][[:alpha:]]')"
    ),
    duckdbTypes == "VARCHAR",
    "FALSE",
    duckdbTypes == "DATE",
    paste0(
      trimmedSources, " IS NOT NULL AND try_strptime(", trimmedSources, ", '", dateFormats,
      "') IS NULL"
    ),
    duckdbTypes == "TIMESTAMP",
    paste0(
      trimmedSources, " IS NOT NULL AND (try_strptime(", datetimeSources, ", '", dateFormats,
      "') IS NULL OR regexp_matches(", trimmedSources, ", '[.,][0-9]{6}[0-9]*[1-9]'))"
    ),
    default = paste0(
      trimmedSources, " IS NOT NULL AND (TRY_CAST(replace(", trimmedSources, ", ',', '.') AS ",
      duckdbTypes, ") IS NULL OR regexp_matches(", trimmedSources, ", '[.,][0-9]{",
      columnMapping$TXT_DEC, "}[0-9]*[1-9]'))"
    )
  )

  # Regra de cada coluna: codificacao no texto tratado, conversao nos demais
  findingRules <- fifelse(
    test = columnMapping$IS_TEXT_CLEANSED,
    yes = "ENCODING",
    no = "CONVERSION"
  )

  # Um apontamento por coluna, nulo quando a coluna esta conforme
  findingExpressions <- paste0(
    "CASE WHEN ", findingConditions, " THEN {'RULE': '", findingRules, "', 'COLUMN_NAME': '",
    columnMapping$COLUMN_NAME, "', 'OBSERVED_VALUE': ", columnQuoted, "} END"
  )

  ## Cria a tabela longa de apontamentos
  LoggerPipelineBlock("Cria a tabela longa de apontamentos")
  DuckdbExecuteTemplate(
    fileTemplate = "duckdb_create_TABLE_DATA_FINDING.sql",
    tagsTemplate = list(
      tag_table_name = dataType$TABLE_NAME,
      tag_field_count = nrow(columnMapping),
      tag_finding_expressions = stri_flatten(
        str = findingExpressions,
        collapse = ",\n          "
      )
    )
  )

  ## Conta as linhas com apontamento
  LoggerPipelineBlock("Conta as linhas com apontamento")
  findingRowCount <- tbl(
    src = DuckdbConnection(),
    from = I(paste0("dk.INGESTION.", dataType$TABLE_NAME, "_FINDING"))
  ) |>
    distinct(LINE_NUMBER) |>
    count() |>
    DbPull("n") |>
    as.integer64()

  ## Registra os apontamentos no log do pipeline
  LoggerPipelineBlock(
    blockDescription = "Registra os apontamentos no log do pipeline",
    FINDING_ROW_COUNT = as.character(findingRowCount)
  )

  ## Monta os apontamentos: tipagem e linhas com apontamento
  LoggerPipelineBlock("Monta os apontamentos: tipagem e linhas com apontamento")
  dataFinding <- dataType |>
    mutate(FINDING_ROW_COUNT = findingRowCount)

  # Retorna os apontamentos da leitura e da conversao
  return(dataFinding)
}
####
## Fim
#
