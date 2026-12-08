#' @title Fechar a execução do mês
#'
#' @usage
#' IngestionFinishRun(run, tableNames, paths = IngestionGetPaths(),
#'   pathExtract = file.path(targets::tar_path_store(), "extract"))
#'
#' @description
#' Passo `FINISH_RUN` (fase Orchestration, etapa Running). Com todas as tabelas
#' concluídas, copia os ZIPs do mês para o backup, fecha a execução como `COMPLETE`
#' e só então remove os arquivos e tabelas de trabalho e os ZIPs da entrada.
#'
#' @param run Lista devolvida por `IngestionStartRun()`.
#' @param tableNames Vetor de caracteres com o `TABLE_NAME` de cada tabela concluída
#'   (valores de `SEAL_TABLE`).
#' @param paths Lista devolvida por `IngestionGetPaths()`.
#' @param pathExtract Texto com a pasta de trabalho dos arquivos extraídos.
#'
#' @details
#' No pipeline, este passo depende de todos os `SEAL_TABLE`; com alguma tabela em
#' `FAIL`, ele não roda e a execução fica em aberto. A ordem das ações permite repetir o
#' passo: cópia dos ZIPs para o backup, fechamento da execução e, por último, a limpeza
#' do `dk`, de `extract/` e dos ZIPs da entrada. A execução só é fechada com os dois
#' ZIPs conferidos no backup; uma falha no backup deixa a execução em aberto com os
#' arquivos extraídos intactos, e a reexecução repete só este passo, sem refazer a
#' extração nem reabrir o manifesto das tabelas. A cópia funciona também entre
#' sistemas de arquivos diferentes. A tabela conformada `dk.main.<TABELA>` é mantida.
#'
#' @section Fluxo lógico:
#' 1. Copia os ZIPs para o backup do mês e confere os dois arquivos.
#' 1. Fecha a execução como `COMPLETE`.
#' 1. Remove as tabelas de trabalho do `dk` de cada tabela.
#' 1. Remove a pasta `extract/`.
#' 1. Apaga os ZIPs da entrada.
#'
#' @section Estrutura da função:
#' `r flow_embed(
#'   flow_view(IngestionFinishRun, prefix = "#", code = FALSE, narrow = TRUE),
#'   "IngestionFinishRun_fluxo"
#' )`
#'
#' @section Funções chamadas:
#' `r flow_embed(
#'   flow_view_deps(
#'     IngestionFinishRun, max_depth = 2, show_imports = "packages", lines = FALSE
#'   ),
#'   "IngestionFinishRun_dependencias"
#' )`
#'
#' @returns Lista com `id` e `data_referencia` da execução fechada.
#'
#' @examples
#' \dontrun{
#' IngestionFinishRun(run, c("TST_CONTA", "TST_CANAL"))
#' }
#'
#' @seealso \code{\link{IngestionStartRun}}, \code{\link{IngestionSealTable}}
#'
#' @references
#' OpenLineage, run states. \url{https://openlineage.io/docs/spec/run-cycle/}
#'
#' @importFrom cli cli_abort
#' @export
IngestionFinishRun <- function(run, tableNames, paths = IngestionGetPaths(),
                               pathExtract = file.path(targets::tar_path_store(), "extract")) {

  # Copia os ZIPs do mes para o backup e confere os dois arquivos no destino
  zipNames <- IngestionNameZipFile(1:2, run$data_referencia)
  zipSources <- file.path(paths$input, zipNames)
  pathBackup <- file.path(paths$backup, format(run$data_referencia, "%Y%m%d"))
  dir.create(pathBackup, recursive = TRUE, showWarnings = FALSE)
  zipPending <- zipSources[file.exists(zipSources)]
  file.copy(zipPending, pathBackup, overwrite = TRUE, copy.date = TRUE)
  zipBackups <- file.path(pathBackup, zipNames)
  isBackedUp <- file.exists(zipBackups) &
    (!file.exists(zipSources) | file.size(zipBackups) == file.size(zipSources))
  if (!all(isBackedUp)) {
    cli::cli_abort("Backup incompleto em {.path {pathBackup}}: {.file {zipNames[!isBackedUp]}}.")
  }

  # Fecha a execucao do mes somente com o backup confirmado
  DuckdbOracleExecute(TemplateRender(
    fileTemplate = "oracle_update_DI_LOAD_RUN.sql.template",
    tagsTemplate = list(tag_run_id = run$id)
  ))

  # Remove as tabelas de trabalho do dk, mantendo a tabela conformada
  invisible(lapply(tableNames, function(tableName) {
    DuckdbExecute(TemplateRender(
      fileTemplate = "duckdb_drop_TABLE_WORK.sql.template",
      tagsTemplate = list(tag_table_name = tableName)
    ))
  }))

  # Remove os arquivos extraidos
  unlink(pathExtract, recursive = TRUE)

  # Apaga os ZIPs da entrada, ja guardados no backup
  unlink(zipPending)

  list(id = run$id, data_referencia = run$data_referencia)
}
####
## Fim
#
