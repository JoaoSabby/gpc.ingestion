#' @title Copiar a tabela conformada para a _LOAD no Oracle
#'
#' @usage
#' IngestionCopyLoad(tableInfo, tableConstraints, validRows)
#'
#' @description
#' Passo `COPY_LOAD` (fase Serving, etapa Loading). Recria `BDQ.<TABELA>_LOAD` vazia e
#' sem índices, copia a tabela conformada em direct path pelo oraduck e confere a
#' contagem copiada.
#'
#' @param tableInfo Lista com `TABLE_CODE`, `TABLE_NAME`, `BATCH_NUM` e `LOAD_MODE`.
#' @param tableConstraints Lista devolvida por `IngestionReadConstraints()` em `value`.
#' @param validRows Número de linhas válidas, devolvido por `IngestionConformTable()`.
#'
#' @details
#' A `_LOAD` é recriada a cada execução do passo, com a estrutura atual da tabela final,
#' o que permite repetir o passo sem duplicar linhas. O `COPY` do oraduck é atômico:
#' uma linha inválida derruba a cópia inteira e nada fica visível antes do fim. A
#' contagem da `_LOAD` precisa ser igual à da tabela conformada.
#'
#' @section Fluxo lógico:
#' 1. Recria a `_LOAD`.
#' 1. Copia a tabela conformada.
#' 1. Confere a contagem da `_LOAD`.
#'
#' @section Estrutura da função:
#' `r flow_embed(
#'   flow_view(IngestionCopyLoad, prefix = "#", code = FALSE, narrow = TRUE),
#'   "IngestionCopyLoad_fluxo"
#' )`
#'
#' @section Funções chamadas:
#' `r flow_embed(
#'   flow_view_deps(
#'     IngestionCopyLoad, max_depth = 2, show_imports = "packages", lines = FALSE
#'   ),
#'   "IngestionCopyLoad_dependencias"
#' )`
#'
#' @returns Lista com `value` (número de linhas na `_LOAD`) e `manifest` vazio.
#'
#' @examples
#' \dontrun{
#' IngestionCopyLoad(tableInfo, tableConstraints, 997)
#' }
#'
#' @seealso \code{\link{IngestionConformTable}}, \code{\link{IngestionInsertTable}}
#'
#' @references
#' OraDuck: DuckDB extension for Oracle direct path load.
#' \url{https://github.com/hugues31/oraduck}
#'
#' @importFrom cli cli_abort
#' @export
IngestionCopyLoad <- function(tableInfo, tableConstraints, validRows) {

  # Tags comuns da tabela e de suas colunas
  tableTags <- list(tag_table_name = tableInfo$TABLE_NAME)
  columnNames <- tableConstraints$columns$COLUMN_NAME

  # Recria a _LOAD vazia, sem indices, com as colunas da tabela final
  DuckdbOracleExecute(TemplateRender(
    fileTemplate = "oracle_create_TABLE_LOAD.sql.template",
    tagsTemplate = c(tableTags, list(tag_column_names = paste(columnNames, collapse = ", ")))
  ))

  # Copia a tabela conformada em direct path
  DuckdbExecute(TemplateRender(
    fileTemplate = "duckdb_copy_TABLE_LOAD.sql.template",
    tagsTemplate = c(tableTags, list(tag_column_names = paste(sprintf('"%s"', columnNames), collapse = ", ")))
  ))

  # Confere a contagem copiada
  nLoad <- as.numeric(DuckdbOracleQuery(TemplateRender(
    fileTemplate = "oracle_select_TABLE_LOAD_COUNT.sql.template", tagsTemplate = tableTags
  ))$N_LOAD)
  if (nLoad != validRows) {
    cli::cli_abort("A _LOAD tem {nLoad} linhas; esperado {validRows} (linhas válidas).")
  }

  list(value = nLoad, manifest = list())
}
####
## Fim
#
