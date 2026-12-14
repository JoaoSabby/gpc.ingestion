#' @title Ler o histórico de ingestão usado pelo painel
#'
#' @usage
#' ReadIngestionHistory()
#'
#' @description
#' Lê do Oracle o histórico de entregas, a contagem e a amostra dos apontamentos, as
#' combinações de apontamentos na mesma linha e o perfil das colunas dos últimos meses,
#' reunidos em uma lista para o painel de ingestão.
#'
#' @details
#' Cada leitura usa um template Oracle: \code{oracle_select_DI_INGEST_MANIFEST_HISTORY.sql}
#' (entregas com execução e tabela; a entrega vigente é a última \code{CONCLUDED} sem
#' entrega de origem da tabela no mês, pela ordem do UUIDv7, que também dá o instante),
#' \code{oracle_select_DI_INGEST_AUDIT_SUMMARY.sql},
#' \code{oracle_select_DI_INGEST_AUDIT_COMBINATION.sql} e
#' \code{oracle_select_DI_INGEST_AUDIT_SAMPLE.sql} (apontamentos do JSON
#' \code{FINDINGS} lidos com \code{JSON_TABLE}) e
#' \code{oracle_select_DQ_PROFILE_COLUMN_HISTORY.sql}. O perfil fica só com a entrega
#' vigente de cada mês, e os JSON guardados em \code{BLOB} são convertidos em texto.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(ReadIngestionHistory, code = FALSE), "ReadIngestionHistory")`
#'
#' @return Lista com os elementos \code{ingestManifests}, \code{auditSummary},
#'   \code{auditCombinations}, \code{auditSample} e \code{profileHistory}, todos
#'   \code{tibble}.
#'
#' @seealso \code{\link{CreateIngestionDashboard}}, \code{\link{ReadStepDurations}},
#'   \code{\link{DetectProfileDrift}}
#'
#' @references
#' Lex, A.; Gehlenborg, N.; Strobelt, H.; Vuillemot, R.; Pfister, H. (2014). UpSet:
#' Visualization of Intersecting Sets. IEEE Transactions on Visualization and Computer
#' Graphics, 20(12), 1983-1992. \url{https://doi.org/10.1109/TVCG.2014.2346248}
#'
#' Oracle. JSON_TABLE. Oracle Database 19c SQL Language Reference.
#' \url{https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/JSON_TABLE.html}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' ingestionHistory <- ReadIngestionHistory()
#' }
#'
#' @export
ReadIngestionHistory <- function(){

  ## Le as entregas de todo o historico, com a execucao e o nome da tabela
  ingestManifests <- DuckdbOracleQueryTemplate(
    fileTemplate = "oracle_select_DI_INGEST_MANIFEST_HISTORY.sql",
    logger = FALSE
  ) |>
    as_tibble()

  # Colunas da entrega levadas para os apontamentos
  manifestColumns <- ingestManifests |>
    select(ID_DI_INGEST_MANIFEST, TABLE_NAME, DATA_REFERENCIA, IS_CURRENT)

  ## Le os apontamentos de todo o historico por entrega, regra, constraint e coluna
  auditSummary <- DuckdbOracleQueryTemplate(
    fileTemplate = "oracle_select_DI_INGEST_AUDIT_SUMMARY.sql",
    logger = FALSE
  ) |>
    as_tibble() |>
    inner_join(
      y = manifestColumns,
      by = "ID_DI_INGEST_MANIFEST"
    )

  ## Le as combinacoes de apontamentos na mesma linha, para o grafico UpSet
  auditCombinations <- DuckdbOracleQueryTemplate(
    fileTemplate = "oracle_select_DI_INGEST_AUDIT_COMBINATION.sql",
    logger = FALSE
  ) |>
    as_tibble() |>
    inner_join(
      y = manifestColumns,
      by = "ID_DI_INGEST_MANIFEST"
    )

  ## Le a amostra das linhas com apontamento de cada entrega
  auditSample <- DuckdbOracleQueryTemplate(
    fileTemplate = "oracle_select_DI_INGEST_AUDIT_SAMPLE.sql",
    tagsTemplate = list(tag_sample_lines = ConfigGet("report_audit_sample_lines")),
    logger = FALSE
  ) |>
    as_tibble() |>
    inner_join(
      y = manifestColumns,
      by = "ID_DI_INGEST_MANIFEST"
    )

  ## Le o perfil das colunas nos ultimos meses

  # Primeiro mes exibido, contado a partir do primeiro dia do mes atual
  firstMonth <- floor_date(today(), unit = "month") - months(ConfigGet("report_profile_months"))

  # Perfil dos meses exibidos
  profileHistory <- DuckdbOracleQueryTemplate(
    fileTemplate = "oracle_select_DQ_PROFILE_COLUMN_HISTORY.sql",
    tagsTemplate = list(tag_first_month = as.character(firstMonth)),
    logger = FALSE
  ) |>
    as_tibble()

  # Somente o perfil da entrega vigente de cada mes, com o nome da tabela
  profileHistory <- profileHistory |>
    inner_join(
      y = ingestManifests |>
        filter(IS_CURRENT == 1) |>
        select(ID_DI_INGEST_MANIFEST, TABLE_NAME),
      by = "ID_DI_INGEST_MANIFEST"
    ) |>
    select(-ID_DI_INGEST_RUN, -ID_DI_INGEST_MANIFEST) |>
    arrange(TABLE_NAME, DATA_REFERENCIA, COLUMN_NAME)

  # Valores em JSON guardados em BLOB convertidos para texto; BLOB nulo vira ausente
  profileHistory <- profileHistory |>
    mutate(across(
      .cols = c(TOP_VALUES, CATEGORY_VALUES),
      .fns = function(blobValues){
        map_chr(
          .x = blobValues,
          .f = function(blobValue){

            # Texto ausente quando o BLOB e nulo
            jsonText <- NA_character_

            # Com BLOB, converte os bytes em texto
            if(!is.null(blobValue)){
              jsonText <- rawToChar(blobValue)
            }

            # Retorna o JSON em texto
            return(jsonText)
          }
        )
      }
    ))

  ## Junta as leituras
  ingestionHistory <- list(
    ingestManifests = ingestManifests,
    auditSummary = auditSummary,
    auditCombinations = auditCombinations,
    auditSample = auditSample,
    profileHistory = profileHistory
  )

  # Retorna o historico usado pelo painel
  return(ingestionHistory)
}
####
## Fim
#
