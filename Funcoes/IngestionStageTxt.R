#' @title Importar o TXT para o stage no dk
#'
#' @usage
#' IngestionStageTxt(tableInfo, txtPath, layoutColumns)
#'
#' @description
#' Passo `STAGE_TXT` (fase Ingestion, etapa Staging). Importa o TXT para
#' `dk.main.<TABELA>_STAGE`, uma linha física por registro, com o número da linha, a
#' quantidade de campos e as colunas do layout em `VARCHAR`, e confere R1.
#'
#' @param tableInfo Lista com `TABLE_CODE`, `TABLE_NAME`, `BATCH_NUM` e `LOAD_MODE`.
#' @param txtPath Texto com o caminho do TXT extraído.
#' @param layoutColumns Vetor de caracteres com os nomes das colunas, na ordem do TXT.
#'
#' @details
#' A leitura é feita primeiro em UTF-8. Se o DuckDB acusar byte inválido para UTF-8, o
#' arquivo inteiro é relido em CP1252, e a codificação usada vai para o manifesto
#' (`FILE_ENCODING`). Qualquer outro erro de leitura é repassado. Os campos são separados
#' por `;`.
#'
#' **R1:** as linhas lidas precisam ser consecutivas, de 1 até a última, e o arquivo não
#' pode estar vazio.
#'
#' Como o stage foi refeito, as contagens dos passos seguintes são limpas no manifesto.
#'
#' @section Fluxo lógico:
#' 1. Monta as expressões das colunas do layout.
#' 1. Lê em UTF-8; com erro de codificação, relê em CP1252.
#' 1. Conta as linhas e confere R1.
#'
#' @section Estrutura da função:
#' `r flow_embed(
#'   flow_view(IngestionStageTxt, prefix = "#", code = FALSE, narrow = TRUE),
#'   "IngestionStageTxt_fluxo"
#' )`
#'
#' @section Funções chamadas:
#' `r flow_embed(
#'   flow_view_deps(
#'     IngestionStageTxt, max_depth = 2, show_imports = "packages", lines = FALSE
#'   ),
#'   "IngestionStageTxt_dependencias"
#' )`
#'
#' @returns Lista com `value` (número de linhas lidas) e `manifest` (`TOTAL_ROW_COUNT`,
#'   `FILE_ENCODING` e as contagens seguintes como `NULL`).
#'
#' @examples
#' \dontrun{
#' IngestionStageTxt(tableInfo, "/tmp/extract/tstv01.txt", c("COD", "NOME"))
#' }
#'
#' @seealso \code{\link{IngestionReadLayout}}, \code{\link{IngestionCleanseStage}}
#'
#' @references
#' DuckDB. CSV Import. \url{https://duckdb.org/docs/stable/data/csv/overview}
#'
#' Basel Committee on Banking Supervision (2013). BCBS 239, princípio 3.
#' \url{https://www.bis.org/publ/bcbs239.pdf}
#'
#' @importFrom cli cli_abort
#' @export
IngestionStageTxt <- function(tableInfo, txtPath, layoutColumns) {

  # Uma coluna VARCHAR por campo do layout, na ordem do TXT
  stageTags <- list(
    tag_table_name = tableInfo$TABLE_NAME,
    tag_txt_file_path = txtPath,
    tag_line_delimiter = intToUtf8(31L),
    tag_field_delimiter = ";",
    tag_column_expressions = paste(
      sprintf('FIELDS[%d] AS "%s"', seq_along(layoutColumns), layoutColumns),
      collapse = ",\n  "
    )
  )

  # Le em UTF-8; somente erro de codificacao leva a releitura em CP1252
  fileEncoding <- tryCatch(
    {
      DuckdbExecute(TemplateRender(
        fileTemplate = "duckdb_create_TABLE_STAGE.sql.template",
        tagsTemplate = c(stageTags, list(tag_file_encoding = "utf-8"))
      ))
      "UTF-8"
    },
    error = function(readError) {
      if (!grepl("invalid unicode", conditionMessage(readError), ignore.case = TRUE)) {
        stop(readError)
      }
      DuckdbExecute(TemplateRender(
        fileTemplate = "duckdb_create_TABLE_STAGE.sql.template",
        tagsTemplate = c(stageTags, list(tag_file_encoding = "CP1252"))
      ))
      "CP1252"
    }
  )

  # R1: linhas consecutivas de 1 ate a ultima, arquivo nao vazio
  stageCount <- DuckdbGetQuery(TemplateRender(
    fileTemplate = "duckdb_select_TABLE_STAGE_COUNT.sql.template",
    tagsTemplate = list(tag_table_name = tableInfo$TABLE_NAME)
  ))
  nRows <- as.numeric(stageCount$N_ROWS)
  if (nRows == 0 || nRows != as.numeric(stageCount$N_LAST_LINE)) {
    cli::cli_abort("R1: linhas lidas ({nRows}) diferem da última linha ({stageCount$N_LAST_LINE}) ou arquivo vazio.")
  }

  list(
    value = nRows,
    manifest = list(
      TOTAL_ROW_COUNT = nRows,
      FILE_ENCODING = fileEncoding,
      REJECTED_ROW_COUNT = NA,
      VALID_ROW_COUNT = NA,
      INSERTED_ROW_COUNT = NA,
      EXISTING_ROW_COUNT = NA
    )
  )
}
####
## Fim
#
