#' @title Extrair o TXT da tabela do ZIP do lote
#'
#' @usage
#' IngestionExtractTxt(run, tableInfo, pathInput = IngestionGetPaths()$input,
#'   pathExtract = file.path(targets::tar_path_store(), "extract"))
#'
#' @description
#' Passo `EXTRACT_TXT` (fase Ingestion, etapa Extracting). Extrai `<TABLE_CODE>.txt` do
#' ZIP do lote da tabela, calcula o hash e o tamanho e recusa, nas tabelas no modo `DATA_REFERENCIA`, um
#' arquivo idêntico ao de outro mês já carregado.
#'
#' @param run Lista devolvida por `IngestionStartRun()`.
#' @param tableInfo Lista com `TABLE_CODE`, `TABLE_NAME`, `BATCH_NUM` e `LOAD_MODE`.
#' @param pathInput Texto com a pasta dos ZIPs de entrada.
#' @param pathExtract Texto com a pasta de trabalho dos arquivos extraídos, dentro do
#'   store do mês.
#'
#' @details
#' O TXT é localizado no ZIP pelo nome `<TABLE_CODE>.txt`, sem distinção entre
#' maiúsculas e minúsculas. Um TXT idêntico (mesmo SHA-256) ao de uma carga no modo `DATA_REFERENCIA` já
#' concluída em outro mês indica arquivo repetido pelo extrator e interrompe a tabela.
#' Nas tabelas no modo `PRIMARY_KEY`, o mesmo arquivo é inofensivo, porque só chaves novas
#' entram. No `_targets.R`, o passo usa `format = "file"`: se o arquivo extraído sumir,
#' o passo é refeito.
#'
#' @section Fluxo lógico:
#' 1. Monta o caminho do ZIP do lote.
#' 1. Extrai o TXT.
#' 1. Calcula hash e tamanho.
#' 1. Nas tabelas no modo `DATA_REFERENCIA`, procura o hash em cargas concluídas de outros meses.
#'
#' @section Estrutura da função:
#' `r flow_embed(
#'   flow_view(IngestionExtractTxt, prefix = "#", code = FALSE, narrow = TRUE),
#'   "IngestionExtractTxt_fluxo"
#' )`
#'
#' @section Funções chamadas:
#' `r flow_embed(
#'   flow_view_deps(
#'     IngestionExtractTxt, max_depth = 2, show_imports = "packages", lines = FALSE
#'   ),
#'   "IngestionExtractTxt_dependencias"
#' )`
#'
#' @returns Lista com `value` (caminho do TXT extraído) e `manifest` (`SOURCE_ZIP`,
#'   `SOURCE_FILE`, `FILE_SHA256`, `FILE_SIZE_BYTES`).
#'
#' @examples
#' \dontrun{
#' IngestionExtractTxt(run, tableInfo)
#' }
#'
#' @seealso \code{\link{IngestionExtractLayout}}, \code{\link{IngestionRunStep}}
#'
#' @references
#' Kimball, R. e Caserta, J. (2004). The Data Warehouse ETL Toolkit. Wiley (Extracting).
#'
#' @importFrom cli cli_abort
#' @export
IngestionExtractTxt <- function(run, tableInfo, pathInput = IngestionGetPaths()$input,
                                pathExtract = file.path(targets::tar_path_store(), "extract")) {

  # ZIP do lote da tabela no mes de referencia
  zipPath <- file.path(pathInput, IngestionNameZipFile(tableInfo$BATCH_NUM, run$data_referencia))

  # Extrai o TXT da tabela
  txtPath <- IngestionExtractZipEntry(
    zipPath = zipPath,
    entryPattern = sprintf("^%s\\.txt$", tableInfo$TABLE_CODE),
    pathExtract = pathExtract
  )
  fileSha256 <- FileSha256(txtPath)

  # DATA_REFERENCIA: o mesmo arquivo ja carregado em outro mes e erro
  if (identical(tableInfo$LOAD_MODE, "DATA_REFERENCIA")) {
    nLoaded <- as.numeric(DuckdbGetQuery(TemplateRender(
      fileTemplate = "duckdb_select_DI_LOAD_MANIFEST_HASH.sql.template",
      tagsTemplate = list(
        tag_table_code = tableInfo$TABLE_CODE,
        tag_file_sha256 = fileSha256,
        tag_run_id = run$id
      )
    ))$N_LOADED)
    if (nLoaded > 0) {
      cli::cli_abort("O TXT {.file {basename(txtPath)}} já foi carregado em outro mês (SHA-256 {fileSha256}).")
    }
  }

  list(
    value = txtPath,
    manifest = list(
      SOURCE_ZIP = basename(zipPath),
      SOURCE_FILE = basename(txtPath),
      FILE_SHA256 = fileSha256,
      FILE_SIZE_BYTES = as.numeric(file.size(txtPath))
    )
  )
}
####
## Fim
#
