#' @title Fechar a tabela carregada
#'
#' @usage
#' IngestionCloseTable(run, tableInfo, reconciledRows)
#'
#' @description
#' Passo `CLOSE_TABLE` (fase Serving, etapa Reconciling). Com a reconciliação aprovada,
#' fecha para escrita o que foi carregado, atualiza as estatísticas e remove a `_LOAD`.
#' É o último passo da tabela: com ele em `COMPLETE`, a tabela está concluída.
#'
#' @param run Lista devolvida por `IngestionStartRun()`.
#' @param tableInfo Lista com `TABLE_CODE`, `TABLE_NAME`, `BATCH_NUM` e `LOAD_MODE`.
#' @param reconciledRows Número de linhas inseridas, devolvido por
#'   `IngestionReconcileTable()`; zero em uma tabela APPEND indica que a partição do
#'   mês não foi criada.
#'
#' @details
#' **APPEND:** a partição do mês é renomeada para
#' `P_<TABELA>_DATA_REFERENCIA_YYYYMMDD` e colocada em `READ ONLY`; as estatísticas são
#' da partição. **INCREMENTAL:** a tabela volta a `READ ONLY` e as estatísticas são da
#' tabela inteira. Todos os comandos conferem o dicionário antes de agir e podem ser
#' repetidos.
#'
#' Quando todas as linhas do arquivo APPEND foram rejeitadas, nenhuma linha foi
#' inserida e a partição do mês não existe (a partição por intervalo só é criada pela
#' inserção). Nesse caso não há partição a renomear nem estatística a atualizar; o
#' passo só remove a `_LOAD`, e as rejeições ficam em `DI_LOAD_AUDIT`.
#'
#' @section Fluxo lógico:
#' 1. Fecha a partição (APPEND) ou a tabela (INCREMENTAL).
#' 1. Atualiza as estatísticas.
#' 1. Remove a `_LOAD`.
#'
#' @section Funções chamadas:
#' `DuckdbOracleExecute()`, `TemplateRender()`.
#'
#' @returns Lista com `value` (`TABLE_NAME`, usado no fechamento da execução) e
#'   `manifest` vazio.
#'
#' @examples
#' \dontrun{
#' IngestionCloseTable(run, tableInfo, 997)
#' }
#'
#' @seealso [IngestionReconcileTable()], [IngestionFinishRun()]
#'
#' @references
#' Oracle Database PL/SQL Packages and Types Reference 19c: DBMS_STATS.
#' \url{https://docs.oracle.com/en/database/oracle/oracle-database/19/arpls/DBMS_STATS.html}
#'
#' @export
IngestionCloseTable <- function(run, tableInfo, reconciledRows) {

  # Tags comuns da tabela e nome da particao do mes
  tableTags <- list(tag_table_name = tableInfo$TABLE_NAME)
  partitionName <- sprintf(
    "P_%s_DATA_REFERENCIA_%s", tableInfo$TABLE_NAME, format(run$data_referencia, "%Y%m%d")
  )
  isAppend <- identical(tableInfo$LOAD_MODE, "APPEND")

  # APPEND sem linha inserida nao cria a particao do mes: nada a fechar
  hasPartition <- isAppend && reconciledRows > 0

  # APPEND fecha a particao do mes; INCREMENTAL fecha a tabela
  if (hasPartition) {
    DuckdbOracleExecute(TemplateRender(
      fileTemplate = "oracle_alter_PARTITION_READ_ONLY.sql.template",
      tagsTemplate = c(tableTags, list(
        tag_partition_name = partitionName,
        tag_data_reference_date = format(run$data_referencia)
      ))
    ))
  }
  if (!isAppend) {
    DuckdbOracleExecute(TemplateRender(
      fileTemplate = "oracle_alter_TABLE_READ_ONLY.sql.template", tagsTemplate = tableTags
    ))
  }

  # Estatisticas da particao do mes ou da tabela inteira; APPEND vazio nao muda a tabela
  if (hasPartition || !isAppend) {
    DuckdbOracleExecute(TemplateRender(
      fileTemplate = "oracle_gather_TABLE_STATS.sql.template",
      tagsTemplate = c(tableTags, list(
        tag_partition_literal = if (hasPartition) sprintf("'%s'", partitionName) else "NULL"
      ))
    ))
  }

  # Remove a _LOAD, ja reconciliada
  DuckdbOracleExecute(TemplateRender(
    fileTemplate = "oracle_drop_TABLE_LOAD.sql.template", tagsTemplate = tableTags
  ))

  list(value = tableInfo$TABLE_NAME, manifest = list())
}
####
## Fim
#
