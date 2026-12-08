#' @title Inserir a _LOAD na tabela final
#'
#' @usage
#' IngestionInsertTable(run, tableInfo, tableConstraints, loadCounts)
#'
#' @description
#' Passo `INSERT_TABLE` (fase Serving, etapa Loading). Insere as linhas da `_LOAD` na
#' tabela final conforme o modo de carga e confere R3.
#'
#' @param run Lista devolvida por `IngestionStartRun()`.
#' @param tableInfo Lista com `TABLE_CODE`, `TABLE_NAME`, `BATCH_NUM` e `LOAD_MODE`.
#' @param tableConstraints Lista devolvida por `IngestionReadConstraints()` em `value`.
#' @param loadCounts Lista devolvida por `IngestionCopyLoad()` em `value`, com
#'   `load_rows` (linhas na `_LOAD`) e `existing_rows` (chaves que já existiam na tabela
#'   final antes da carga).
#'
#' @details
#' **DATA_REFERENCIA:** a partição do mês precisa estar vazia. Se ela já tiver exatamente as
#' linhas da `_LOAD`, a inserção foi feita em uma execução anterior e é tratada como
#' feita; outra contagem é erro.
#'
#' **PRIMARY_KEY:** a tabela é aberta para escrita e recebe só as chaves ausentes. Os
#' registros de origem nunca mudam, então a chave basta e nada é atualizado. Repetir a
#' inserção não duplica dados. As existentes vêm do `COPY_LOAD`, contadas antes do
#' `INSERT`; as inseridas esperadas são `load_rows - existing_rows`. Se o `INSERT` não
#' inserir nada e nenhuma linha da `_LOAD` faltar na tabela final, a inserção foi feita
#' por uma execução que caiu antes de registrar o passo, e as esperadas são registradas.
#'
#' **R3:** válidas = inseridas + existentes, com existentes = 0 em DATA_REFERENCIA.
#'
#' @section Fluxo lógico:
#' 1. Valida o modo de carga e as contagens do `COPY_LOAD`.
#' 1. DATA_REFERENCIA: conta a partição do mês; insere se vazia; aceita se já completa.
#' 1. PRIMARY_KEY: abre a tabela e insere as chaves novas; sem inserção, confere se a
#'     `_LOAD` inteira já está na tabela final.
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
#' IngestionInsertTable(run, tableInfo, tableConstraints,
#'   list(load_rows = 997, existing_rows = 12))
#' }
#'
#' @seealso \code{\link{IngestionCopyLoad}}, \code{\link{IngestionReconcileTable}}
#'
#' @references
#' Oracle Database SQL Language Reference 19c: INSERT (hint APPEND).
#' \url{https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/INSERT.html}
#'
#' @importFrom cli cli_abort
#' @importFrom rlang caller_env
#' @export
IngestionInsertTable <- function(run, tableInfo, tableConstraints, loadCounts) {

  # Valida o modo de carga
  if (!tableInfo$LOAD_MODE %in% c("DATA_REFERENCIA", "PRIMARY_KEY")) {
    cli::cli_abort("Modo de carga inválido: {.val {tableInfo$LOAD_MODE}}.")
  }

  # Valida as contagens do COPY_LOAD antes de qualquer operacao no banco
  countsValid <- is.list(loadCounts) &&
    all(vapply(loadCounts[c("load_rows", "existing_rows")], function(countValue) {
      is.numeric(countValue) && length(countValue) == 1L && is.finite(countValue) && countValue >= 0
    }, logical(1))) &&
    loadCounts$existing_rows <= loadCounts$load_rows
  if (!isTRUE(countsValid)) {
    cli::cli_abort(
      "{.arg loadCounts} deve trazer {.field load_rows} e {.field existing_rows}: contagens não negativas, com existentes até o total.",
      call = rlang::caller_env()
    )
  }

  # Tags comuns da tabela e de suas colunas
  tableTags <- list(tag_table_name = tableInfo$TABLE_NAME)
  columnNames <- tableConstraints$columns$COLUMN_NAME
  primaryKeyJoin <- paste(sprintf("t.%1$s = l.%1$s", tableConstraints$primary_key), collapse = " AND ")
  loadRows <- as.numeric(loadCounts$load_rows)
  nExisting <- as.numeric(loadCounts$existing_rows)

  # DATA_REFERENCIA: insere somente com a particao do mes vazia
  if (identical(tableInfo$LOAD_MODE, "DATA_REFERENCIA")) {
    nMonth <- as.numeric(DuckdbOracleQuery(TemplateRender(
      fileTemplate = "oracle_select_TABLE_REFERENCE_COUNT.sql",
      tagsTemplate = c(tableTags, list(tag_data_reference_date = format(run$data_referencia)))
    ))$N_ROWS)
    if (nMonth != 0 && nMonth != loadRows) {
      cli::cli_abort("A partição do mês já tem {nMonth} linhas; esperado 0 ou {loadRows}.")
    }
    nInserted <- if (nMonth == loadRows) {
      nMonth
    } else {
      DuckdbOracleExecute(TemplateRender(
        fileTemplate = "oracle_insert_TABLE_DATA_REFERENCIA.sql",
        tagsTemplate = c(tableTags, list(tag_column_names = paste(columnNames, collapse = ", ")))
      ))
    }
  }

  # PRIMARY_KEY: abre a tabela e insere somente as chaves novas
  if (identical(tableInfo$LOAD_MODE, "PRIMARY_KEY")) {
    DuckdbOracleExecute(TemplateRender(
      fileTemplate = "oracle_alter_TABLE_READ_WRITE.sql", tagsTemplate = tableTags
    ))
    nInserted <- as.numeric(DuckdbOracleExecute(TemplateRender(
      fileTemplate = "oracle_insert_TABLE_PRIMARY_KEY.sql",
      tagsTemplate = c(tableTags, list(
        tag_column_names = paste(columnNames, collapse = ", "),
        tag_load_column_names = paste(sprintf("l.%s", columnNames), collapse = ", "),
        tag_primary_key_join = primaryKeyJoin
      ))
    )))

    # Sem insercao e sem linha faltando: a execucao anterior inseriu e caiu antes do registro
    nMissing <- if (nInserted == 0) {
      as.numeric(DuckdbOracleQuery(TemplateRender(
        fileTemplate = "oracle_select_TABLE_LOAD_MISSING.sql",
        tagsTemplate = c(tableTags, list(tag_primary_key_join = primaryKeyJoin))
      ))$N_MISSING)
    } else {
      NA_real_
    }
    if (identical(nMissing, 0)) {
      nInserted <- loadRows - nExisting
    }
  }

  # R3: validas = inseridas + existentes
  nInserted <- as.numeric(nInserted)
  if (nInserted + nExisting != loadRows ||
      (identical(tableInfo$LOAD_MODE, "DATA_REFERENCIA") && nExisting != 0)) {
    cli::cli_abort("R3: válidas ({loadRows}) diferem de inseridas ({nInserted}) + existentes ({nExisting}).")
  }

  list(
    value = nInserted,
    manifest = list(INSERTED_ROW_COUNT = nInserted, EXISTING_ROW_COUNT = nExisting)
  )
}
####
## Fim
#
