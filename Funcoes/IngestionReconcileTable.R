#' @title Reconciliar a carga com a tabela final (R4)
#'
#' @usage
#' IngestionReconcileTable(tableInfo, tableConstraints, insertedRows)
#'
#' @description
#' `r lifecycle::badge("homologado")`
#'
#' Passo `RECONCILE_TABLE` (fase Serving, etapa Reconciling). Confere que toda linha da
#' `_LOAD` está na tabela final, pela chave primária.
#'
#' @details
#' **R4:** nenhuma linha da `_LOAD` pode faltar na tabela final. A conferência vale para
#' os dois modos de carga: no modo DATA_REFERENCIA confirma a inserção do mês; no modo PRIMARY_KEY confirma
#' que as chaves novas entraram e as existentes já estavam lá. A `_LOAD` só é removida
#' depois, em `SEAL_TABLE`; se a R4 falhar, a tabela continua aberta para correção.
#'
#' @section Estrutura da Função:
#' `r flow_embed(flow_view(IngestionReconcileTable, prefix = "##", code = FALSE,
#'   narrow = TRUE), "IngestionReconcileTable_fluxo")`
#'
#' @section Funções Chamadas:
#' `r flow_embed(flow_view_deps(IngestionReconcileTable, max_depth = 2,
#'   show_imports = "packages", lines = FALSE), "IngestionReconcileTable_dependencias")`
#'
#' @section Ciclo de Vida:
#' Função em estágio homologado.
#'
#' @param tableInfo Lista com `TABLE_CODE`, `TABLE_NAME`, `BATCH_NUM` e `LOAD_MODE`.
#' @param tableConstraints Lista devolvida por `IngestionReadConstraints()` em `value`.
#' @param insertedRows Número de linhas inseridas, devolvido por
#'   `IngestionInsertTable()`; liga este passo ao anterior.
#'
#' @returns Lista com `value` (`insertedRows`) e `manifest` vazio.
#'
#' @family Serving
#'
#' @seealso \code{\link{IngestionInsertTable}}, \code{\link{IngestionSealTable}}
#'
#' @references
#' Basel Committee on Banking Supervision (2013). BCBS 239, princípio 3.
#' \url{https://www.bis.org/publ/bcbs239.pdf}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' IngestionReconcileTable(tableInfo, tableConstraints, 997)
#' }
#'
#' @importFrom cli cli_abort
#'
#' @export
IngestionReconcileTable <- function(tableInfo, tableConstraints, insertedRows){

  ## Linhas da _LOAD sem correspondente na tabela final, pela PK
  nMissing <- as.numeric(DuckdbOracleQuery(TemplateRender(
    fileTemplate = "oracle_select_TABLE_LOAD_MISSING.sql",
    tagsTemplate = list(
      tag_table_name = tableInfo$TABLE_NAME,
      tag_primary_key_join = paste(sprintf("t.%1$s = l.%1$s", tableConstraints$primary_key), collapse = " AND ")
    )
  ))$N_MISSING)

  ## R4: nenhuma linha valida pode faltar no destino
  if(nMissing != 0){
    cli::cli_abort("R4: {nMissing} linhas da _LOAD não estão na tabela final.")
  }

  list(value = insertedRows, manifest = list())
}
####
## Fim
#
