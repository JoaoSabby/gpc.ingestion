#' @title Inserir a _LOAD na tabela final
#'
#' @usage
#' IngestionInsertTable(run, tableInfo, tableConstraints, loadRows)
#'
#' @description
#' Passo `INSERT_TABLE` (fase Serving, etapa Loading). Insere as linhas da `_LOAD` na
#' tabela final conforme o modo de carga e confere R3.
#'
#' @param run Lista devolvida por `IngestionStartRun()`.
#' @param tableInfo Lista com `TABLE_CODE`, `TABLE_NAME`, `BATCH_NUM` e `LOAD_MODE`.
#' @param tableConstraints Lista devolvida por `IngestionReadConstraints()` em `value`.
#' @param loadRows Número de linhas na `_LOAD`, devolvido por `IngestionCopyLoad()`.
#'
#' @details
#' **DATA_REFERENCIA:** a partição do mês precisa estar vazia. Se ela já tiver exatamente as
#' linhas da `_LOAD`, a inserção foi feita em uma execução anterior e é tratada como
#' feita; outra contagem é erro.
#'
#' **PRIMARY_KEY:** a tabela é aberta para escrita e recebe só as chaves ausentes. Os
#' registros de origem nunca mudam, então a chave basta e nada é atualizado. Repetir a
#' inserção não duplica dados.
#'
#' **R3:** válidas = inseridas + existentes, com existentes = 0 em DATA_REFERENCIA.
#'
#' @section Fluxo lógico:
#' 1. DATA_REFERENCIA: conta a partição do mês; insere se vazia; aceita se já completa.
#' 1. PRIMARY_KEY: abre a tabela e insere as chaves novas.
#' 1. Confere R3.
#'
#' @section Estrutura da função:
#' `r flow_embed(
#'   flow_view(IngestionInsertTable, prefix = "#", code = FALSE, narrow = TRUE),
#'   "IngestionInsertTable_fluxo"
#' )`
#'
#' @section Funções chamadas:
#' `r flow_embed(
#'   flow_view_deps(
#'     IngestionInsertTable, max_depth = 2, show_imports = "packages", lines = FALSE
#'   ),
#'   "IngestionInsertTable_dependencias"
#' )`
#'
#' @returns Lista com `value` (número de linhas inseridas) e `manifest`
#'   (`INSERTED_ROW_COUNT` e `EXISTING_ROW_COUNT`).
#'
#' @examples
#' \dontrun{
#' IngestionInsertTable(run, tableInfo, tableConstraints, 997)
#' }
#'
#' @seealso \code{\link{IngestionCopyLoad}}, \code{\link{IngestionReconcileTable}}
#'
#' @references
#' Oracle Database SQL Language Reference 19c: INSERT (hint APPEND).
#' \url{https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/INSERT.html}
#'
#' @importFrom cli cli_abort
#' @export
IngestionInsertTable <- function(run, tableInfo, tableConstraints, loadRows) {

  # Valida o modo de carga
  if (!tableInfo$LOAD_MODE %in% c("DATA_REFERENCIA", "PRIMARY_KEY")) {
    cli::cli_abort("Modo de carga inválido: {.val {tableInfo$LOAD_MODE}}.")
  }

  # Tags comuns da tabela e de suas colunas
  tableTags <- list(tag_table_name = tableInfo$TABLE_NAME)
  columnNames <- tableConstraints$columns$COLUMN_NAME
  primaryKeyJoin <- paste(sprintf("t.%1$s = l.%1$s", tableConstraints$primary_key), collapse = " AND ")

  # DATA_REFERENCIA: insere somente com a particao do mes vazia
  if (identical(tableInfo$LOAD_MODE, "DATA_REFERENCIA")) {
    nMonth <- as.numeric(DuckdbOracleQuery(TemplateRender(
      fileTemplate = "oracle_select_TABLE_REFERENCE_COUNT.sql.template",
      tagsTemplate = c(tableTags, list(tag_data_reference_date = format(run$data_referencia)))
    ))$N_ROWS)
    if (nMonth != 0 && nMonth != loadRows) {
      cli::cli_abort("A partição do mês já tem {nMonth} linhas; esperado 0 ou {loadRows}.")
    }
    nInserted <- if (nMonth == loadRows) {
      nMonth
    } else {
      DuckdbOracleExecute(TemplateRender(
        fileTemplate = "oracle_insert_TABLE_DATA_REFERENCIA.sql.template",
        tagsTemplate = c(tableTags, list(tag_column_names = paste(columnNames, collapse = ", ")))
      ))
    }
  }

  # PRIMARY_KEY: abre a tabela e insere somente as chaves novas
  if (identical(tableInfo$LOAD_MODE, "PRIMARY_KEY")) {
    DuckdbOracleExecute(TemplateRender(
      fileTemplate = "oracle_alter_TABLE_READ_WRITE.sql.template", tagsTemplate = tableTags
    ))
    nInserted <- DuckdbOracleExecute(TemplateRender(
      fileTemplate = "oracle_insert_TABLE_PRIMARY_KEY.sql.template",
      tagsTemplate = c(tableTags, list(
        tag_column_names = paste(columnNames, collapse = ", "),
        tag_load_column_names = paste(sprintf("l.%s", columnNames), collapse = ", "),
        tag_primary_key_join = primaryKeyJoin
      ))
    ))
  }

  # R3: validas = inseridas + existentes
  nInserted <- as.numeric(nInserted)
  nExisting <- loadRows - nInserted
  if (nExisting < 0 || (identical(tableInfo$LOAD_MODE, "DATA_REFERENCIA") && nExisting != 0)) {
    cli::cli_abort("R3: válidas ({loadRows}) diferem de inseridas ({nInserted}) + existentes.")
  }

  list(
    value = nInserted,
    manifest = list(INSERTED_ROW_COUNT = nInserted, EXISTING_ROW_COUNT = nExisting)
  )
}
####
## Fim
#
