#' @title Reconciliar a carga com a tabela final (R4)
#'
#' @usage
#' IngestionReconcileTable(tableInfo, tableConstraints, insertedRows)
#'
#' @description
#' Passo `RECONCILE_TABLE` (fase Serving, etapa Reconciling). Confere que toda linha da
#' `_LOAD` está na tabela final, pela chave primária.
#'
#' @param tableInfo Lista com `TABLE_CODE`, `TABLE_NAME`, `BATCH_NUM` e `LOAD_MODE`.
#' @param tableConstraints Lista devolvida por `IngestionReadConstraints()` em `value`.
#' @param insertedRows Número de linhas inseridas, devolvido por
#'   `IngestionInsertTable()`; liga este passo ao anterior.
#'
#' @details
#' **R4:** nenhuma linha da `_LOAD` pode faltar na tabela final. A conferência vale para
#' os dois modos de carga: no modo DATA_REFERENCIA confirma a inserção do mês; no modo PRIMARY_KEY confirma
#' que as chaves novas entraram e as existentes já estavam lá. A `_LOAD` só é removida
#' depois, em `SEAL_TABLE`; se a R4 falhar, a tabela continua aberta para correção.
#'
#' @section Fluxo lógico:
#' 1. Conta as linhas da `_LOAD` ausentes na tabela final.
#' 1. Confere que a contagem é zero.
#'
#' @section Estrutura da função:
#' `r flow_embed(
#'   flow_view(IngestionReconcileTable, prefix = "#", code = FALSE, narrow = TRUE),
#'   "IngestionReconcileTable_fluxo"
#' )`
#'
#' @section Funções chamadas:
#' `r flow_embed(
#'   flow_view_deps(
#'     IngestionReconcileTable, max_depth = 2, show_imports = "packages", lines = FALSE
#'   ),
#'   "IngestionReconcileTable_dependencias"
#' )`
#'
#' @returns Lista com `value` (`insertedRows`) e `manifest` vazio.
#'
#' @examples
#' \dontrun{
#' IngestionReconcileTable(tableInfo, tableConstraints, 997)
#' }
#'
#' @seealso \code{\link{IngestionInsertTable}}, \code{\link{IngestionSealTable}}
#'
#' @references
#' Basel Committee on Banking Supervision (2013). BCBS 239, princípio 3.
#' \url{https://www.bis.org/publ/bcbs239.pdf}
#'
#' @importFrom cli cli_abort
#' @export
IngestionReconcileTable <- function(tableInfo, tableConstraints, insertedRows) {

  # Linhas da _LOAD sem correspondente na tabela final, pela PK
  nMissing <- as.numeric(DuckdbOracleQuery(TemplateRender(
    fileTemplate = "oracle_select_TABLE_LOAD_MISSING.sql.template",
    tagsTemplate = list(
      tag_table_name = tableInfo$TABLE_NAME,
      tag_primary_key_join = paste(sprintf("t.%1$s = l.%1$s", tableConstraints$primary_key), collapse = " AND ")
    )
  ))$N_MISSING)

  # R4: nenhuma linha valida pode faltar no destino
  if (nMissing != 0) {
    cli::cli_abort("R4: {nMissing} linhas da _LOAD não estão na tabela final.")
  }

  list(value = insertedRows, manifest = list())
}
####
## Fim
#
