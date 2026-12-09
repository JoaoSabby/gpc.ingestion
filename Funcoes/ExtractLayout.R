#' @title Extrair o layout da tabela do ZIP do lote
#'
#' @usage
#' ExtractLayout(run, tableInfo, pathInput = GetPaths()$input,
#'   pathExtract = file.path(targets::tar_path_store(), "extract"))
#'
#' @description
#' `r lifecycle::badge("homologado")`
#'
#' Passo `EXTRACT_LAYOUT` (fase Ingestion, etapa Extracting). Extrai o arquivo de layout
#' da tabela do ZIP do lote.
#'
#' @details
#' O layout é o único arquivo do ZIP cujo nome começa por `<TABLE_CODE>` e contém
#' `layout`, sem distinção entre maiúsculas e minúsculas. No `_targets.R`, o passo usa
#' `format = "file"`.
#'
#' @section Estrutura da Função:
#' `r flow_embed(flow_view(ExtractLayout, prefix = "##", code = FALSE,
#'   narrow = TRUE), "ExtractLayout_fluxo")`
#'
#' @section Funções Chamadas:
#' `r flow_embed(flow_view_deps(ExtractLayout, max_depth = 2,
#'   show_imports = "packages", lines = FALSE), "ExtractLayout_dependencias")`
#'
#' @section Ciclo de Vida:
#' Função em estágio homologado.
#'
#' @param run Lista devolvida por `StartRun()`.
#' @param tableInfo Lista com `TABLE_CODE`, `TABLE_NAME`, `BATCH_NUM` e `LOAD_MODE`.
#' @param pathInput Texto com a pasta dos ZIPs de entrada.
#' @param pathExtract Texto com a pasta de trabalho dos arquivos extraídos.
#'
#' @returns Lista com `value` (caminho do layout extraído) e `manifest` vazio.
#'
#' @family Ingestion
#'
#' @seealso \code{\link{ReadLayout}}, \code{\link{RunStep}}
#'
#' @references
#' Kimball, R. e Caserta, J. (2004). The Data Warehouse ETL Toolkit. Wiley (Extracting).
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' ExtractLayout(run, tableInfo)
#' }
#'
#' @export
ExtractLayout <- function(run, tableInfo, pathInput = GetPaths()$input,
                                   pathExtract = file.path(targets::tar_path_store(), "extract")){

  ## ZIP do lote da tabela no mes de referencia
  zipPath <- file.path(pathInput, NameZipFile(tableInfo$BATCH_NUM, run$data_referencia))

  ## Extrai o layout: nome iniciado pelo codigo da tabela e contendo layout
  layoutPath <- ExtractZipEntry(
    zipPath = zipPath,
    entryPattern = sprintf("^%s.*layout", tableInfo$TABLE_CODE),
    pathExtract = pathExtract
  )

  list(value = layoutPath, manifest = list())
}
####
## Fim
#
