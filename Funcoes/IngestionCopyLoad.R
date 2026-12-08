#' @title Copiar a tabela conformada para a _LOAD no Oracle
#'
#' @usage
#' IngestionCopyLoad(tableInfo, tableConstraints, validRows)
#'
#' @description
#' Passo `COPY_LOAD` (fase Serving, etapa Loading). Recria `BDQ.<TABELA>_LOAD` vazia e
#' sem índices, copia a tabela conformada em direct path pelo oraduck, confere a
#' contagem copiada e, no modo `PRIMARY_KEY`, conta as chaves que já existem na tabela
#' final.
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
#' No modo `PRIMARY_KEY`, as linhas da `_LOAD` cuja chave já está na tabela final são
#' contadas aqui, antes do `INSERT_TABLE`, e a contagem fica guardada no resultado do
#' passo. Assim, se o processo cair depois do `INSERT` e antes do registro do passo, a
#' repetição do `INSERT_TABLE` ainda registra as inseridas e as existentes corretas. No
#' modo `DATA_REFERENCIA`, a contagem é zero.
#'
#' @section Fluxo lógico:
#' 1. Recria a `_LOAD`.
#' 1. Copia a tabela conformada.
#' 1. Confere a contagem da `_LOAD`.
#' 1. No modo `PRIMARY_KEY`, conta as chaves da `_LOAD` que já existem na tabela final.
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
#' @returns Lista com `value` e `manifest` vazio. `value` é uma lista com `load_rows`
#'   (linhas na `_LOAD`) e `existing_rows` (linhas cuja chave já estava na tabela final;
#'   zero no modo `DATA_REFERENCIA`).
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
    fileTemplate = "oracle_create_TABLE_LOAD.sql",
    tagsTemplate = c(tableTags, list(tag_column_names = paste(columnNames, collapse = ", ")))
  ))

  # Copia a tabela conformada em direct path
  DuckdbExecute(TemplateRender(
    fileTemplate = "duckdb_copy_TABLE_LOAD.sql",
    tagsTemplate = c(tableTags, list(tag_column_names = paste(sprintf('"%s"', columnNames), collapse = ", ")))
  ))

  # Confere a contagem copiada
  nLoad <- as.numeric(DuckdbOracleQuery(TemplateRender(
    fileTemplate = "oracle_select_TABLE_LOAD_COUNT.sql", tagsTemplate = tableTags
  ))$N_LOAD)
  if (nLoad != validRows) {
    cli::cli_abort("A _LOAD tem {nLoad} linhas; esperado {validRows} (linhas válidas).")
  }

  # PRIMARY_KEY: conta, antes do INSERT, as chaves que ja existem na tabela final
  nExisting <- 0
  if (identical(tableInfo$LOAD_MODE, "PRIMARY_KEY")) {
    nExisting <- as.numeric(DuckdbOracleQuery(TemplateRender(
      fileTemplate = "oracle_select_TABLE_LOAD_EXISTING.sql",
      tagsTemplate = c(tableTags, list(tag_primary_key_join = paste(
        sprintf("t.%1$s = l.%1$s", tableConstraints$primary_key), collapse = " AND "
      )))
    ))$N_EXISTING)
  }

  list(value = list(load_rows = nLoad, existing_rows = nExisting), manifest = list())
}
####
## Fim
#
