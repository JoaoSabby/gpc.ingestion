#' @title Conferir a contagem de linhas do TXT (R1)
#'
#' @usage
#' CheckDataCount(sourceDate, sourceLayout)
#'
#' @description
#' Nó da fase Validation. Confere a leitura com a contagem independente do TXT e com o
#' total do layout (R1) e conta as linhas lidas, válidas e rejeitadas até aqui.
#'
#' @details
#' R1: a quantidade de linhas lidas é igual à `QTD TOTAL DE REGISTROS` do rodapé do layout,
#' e o número da última linha lida não passa das linhas contadas pelo sistema operacional
#' (\code{\link{CountLinesTxt}}). TXT vazio também interrompe. As rejeitadas são as linhas
#' com ao menos um apontamento na tabela longa; as constraints da `_STAGE` e a chave
#' repetida ainda podem rejeitar mais linhas, e as contagens finais saem da
#' \code{\link{PublishAudit}}. Contagens em `integer64`.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(CheckDataCount, code = FALSE), "CheckDataCount")`
#'
#' @param sourceDate `tibble` devolvido por \code{\link{CheckSourceDate}}.
#' @param sourceLayout `tibble` devolvido por \code{\link{LoadSourceLayout}}, com
#'   `RECORD_COUNT`.
#'
#' @return `sourceDate` acrescido de `TOTAL_ROW_COUNT`, `VALID_ROW_COUNT` e
#'   `REJECTED_ROW_COUNT` (`integer64`).
#'
#' @seealso \code{\link{CountLinesTxt}}, \code{\link{PublishAudit}}
#'
#' @references
#' ISO 8000-8:2015. Data quality, Part 8: Information and data quality: Concepts and
#' measuring.
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' dataCount <- CheckDataCount(
#'   sourceDate = sourceDate,
#'   sourceLayout = sourceLayout
#' )
#' }
#'
#' @export
CheckDataCount <- function(sourceDate, sourceLayout){

  ## Le o numero da ultima linha lida
  LoggerPipelineBlock("Le o numero da ultima linha lida")
  lastLine <- tbl(
    src = DuckdbConnection(),
    from = I(paste0("dk.INGESTION.", sourceDate$TABLE_NAME, "_SOURCE"))
  ) |>
    summarise(
      N_LAST_LINE = coalesce(
        max(
          LINE_NUMBER,
          na.rm = TRUE
        ),
        0L
      )
    ) |>
    DbPull("N_LAST_LINE") |>
    as.integer64()

  ## Confere a leitura com a contagem independente do TXT e com o layout (R1)
  LoggerPipelineBlock("Confere a leitura com a contagem independente do TXT e com o layout (R1)")

  # Linhas do TXT contadas pelo sistema operacional
  fileLineCount <- CountLinesTxt(sourceDate$FILE_PATH)

  # Interrompe quando o sistema operacional nao contou as linhas do TXT
  if(is.na(fileLineCount)){
    cli_abort("Não foi possível contar as linhas do TXT {.path {sourceDate$FILE_PATH}} pelo wc.")
  }

  # Linhas lidas
  totalRowCount <- sourceDate$SOURCE_ROW_COUNT

  # Total de registros informado no rodape do layout
  recordCount <- sourceLayout$RECORD_COUNT[1L]

  # TXT sem linhas
  isEmptyFile <- (totalRowCount == 0L)

  # Ultima linha lida alem das linhas do TXT
  hasLineDifference <- (lastLine > fileLineCount)

  # Linhas lidas diferentes do total do layout
  hasRecordDifference <- (totalRowCount != recordCount)

  # Interrompe quando o TXT esta vazio ou a leitura diverge do TXT ou do layout
  if(isEmptyFile || hasLineDifference || hasRecordDifference){
    cli_abort("R1: lidas {totalRowCount} linhas, última {lastLine}, TXT com {fileLineCount} linhas, layout com {recordCount} registros.")
  }

  ## Conta as linhas validas e rejeitadas ate aqui
  LoggerPipelineBlock("Conta as linhas validas e rejeitadas ate aqui")

  # Linhas com ao menos um apontamento
  rejectedRowCount <- sourceDate$FINDING_ROW_COUNT

  # Linhas sem apontamento
  validRowCount <- totalRowCount - rejectedRowCount

  ## Registra as contagens no log do pipeline
  LoggerPipelineBlock(
    blockDescription = "Registra as contagens no log do pipeline",
    TOTAL_ROW_COUNT = as.character(totalRowCount),
    FILE_LINE_COUNT = as.character(fileLineCount),
    RECORD_COUNT = as.character(recordCount),
    REJECTED_ROW_COUNT = as.character(rejectedRowCount)
  )

  ## Monta as contagens: conferencia do mes e linhas lidas, validas e rejeitadas
  LoggerPipelineBlock("Monta as contagens: conferencia do mes e linhas lidas, validas e rejeitadas")
  dataCount <- sourceDate |>
    mutate(
      TOTAL_ROW_COUNT = totalRowCount,
      VALID_ROW_COUNT = validRowCount,
      REJECTED_ROW_COUNT = rejectedRowCount
    )

  # Retorna as contagens da entrega
  return(dataCount)
}
####
## Fim
#
