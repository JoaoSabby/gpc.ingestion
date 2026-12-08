#' @title Fechar a execução do mês
#'
#' @usage
#' IngestionFinishRun(run, tableNames, paths = IngestionGetPaths(),
#'   pathExtract = file.path(targets::tar_path_store(), "extract"))
#'
#' @description
#' Passo `FINISH_RUN` (fase Orchestration, etapa Running). Com todas as tabelas
#' concluídas, remove os arquivos e tabelas de trabalho, fecha a execução como
#' `COMPLETE` e move os ZIPs do mês para o backup.
#'
#' @param run Lista devolvida por `IngestionStartRun()`.
#' @param tableNames Vetor de caracteres com o `TABLE_NAME` de cada tabela concluída
#'   (valores de `CLOSE_TABLE`).
#' @param paths Lista devolvida por `IngestionGetPaths()`.
#' @param pathExtract Texto com a pasta de trabalho dos arquivos extraídos.
#'
#' @details
#' No pipeline, este passo depende de todos os `CLOSE_TABLE`; com alguma tabela em
#' `FAIL`, ele não roda e a execução fica em aberto. A ordem das ações permite repetir o
#' passo: limpeza do `dk` e de `extract/`, fechamento da execução e, por último, a
#' movimentação dos ZIPs. Os ZIPs são copiados e depois apagados da entrada, o que
#' funciona também entre sistemas de arquivos diferentes; um ZIP já movido é ignorado.
#' A tabela conformada `dk.main.<TABELA>` é mantida.
#'
#' @section Fluxo lógico:
#' 1. Remove as tabelas de trabalho do `dk` de cada tabela.
#' 1. Remove a pasta `extract/`.
#' 1. Fecha a execução como `COMPLETE`.
#' 1. Copia os ZIPs para o backup do mês, confere e os apaga da entrada.
#'
#' @section Funções chamadas:
#' `DuckdbExecute()`, `DuckdbOracleExecute()`, `TemplateRender()`,
#' `IngestionNameZipFile()`.
#'
#' @returns Lista com `id` e `data_referencia` da execução fechada.
#'
#' @examples
#' \dontrun{
#' IngestionFinishRun(run, c("TST_CONTA", "TST_CANAL"))
#' }
#'
#' @seealso [IngestionStartRun()], [IngestionCloseTable()]
#'
#' @references
#' OpenLineage, run states. \url{https://openlineage.io/docs/spec/run-cycle/}
#'
#' @importFrom cli cli_abort
#' @export
IngestionFinishRun <- function(run, tableNames, paths = IngestionGetPaths(),
                               pathExtract = file.path(targets::tar_path_store(), "extract")) {

  # Remove as tabelas de trabalho do dk, mantendo a tabela conformada
  invisible(lapply(tableNames, function(tableName) {
    DuckdbExecute(TemplateRender(
      fileTemplate = "duckdb_drop_TABLE_WORK.sql.template",
      tagsTemplate = list(tag_table_name = tableName)
    ))
  }))

  # Remove os arquivos extraidos
  unlink(pathExtract, recursive = TRUE)

  # Fecha a execucao do mes
  DuckdbOracleExecute(TemplateRender(
    fileTemplate = "oracle_update_DI_LOAD_RUN.sql.template",
    tagsTemplate = list(tag_run_id = run$id)
  ))

  # Copia os ZIPs ainda na entrada para o backup do mes e os apaga da entrada
  zipSources <- file.path(paths$input, IngestionNameZipFile(1:2, run$data_referencia))
  zipSources <- zipSources[file.exists(zipSources)]
  pathBackup <- file.path(paths$backup, format(run$data_referencia, "%Y%m%d"))
  dir.create(pathBackup, recursive = TRUE, showWarnings = FALSE)
  isCopied <- file.copy(zipSources, pathBackup, overwrite = TRUE, copy.date = TRUE)
  if (!all(isCopied)) {
    cli::cli_abort("Falha ao copiar para o backup: {.file {basename(zipSources[!isCopied])}}.")
  }
  unlink(zipSources)

  list(id = run$id, data_referencia = run$data_referencia)
}
####
## Fim
#
