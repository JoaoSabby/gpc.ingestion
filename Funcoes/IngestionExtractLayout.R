#' @title Extrair o layout da tabela do ZIP do lote
#'
#' @usage
#' IngestionExtractLayout(run, tableInfo, pathInput = IngestionGetPaths()$input,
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
#' `r flow_embed(flow_view(IngestionExtractLayout, prefix = "##", code = FALSE,
#'   narrow = TRUE), "IngestionExtractLayout_fluxo")`
#'
#' @section Funções Chamadas:
#' `r flow_embed(flow_view_deps(IngestionExtractLayout, max_depth = 2,
#'   show_imports = "packages", lines = FALSE), "IngestionExtractLayout_dependencias")`
#'
#' @section Ciclo de Vida:
#' Função em estágio homologado.
#'
#' @param run Lista devolvida por `IngestionStartRun()`.
#' @param tableInfo Lista com `TABLE_CODE`, `TABLE_NAME`, `BATCH_NUM` e `LOAD_MODE`.
#' @param pathInput Texto com a pasta dos ZIPs de entrada.
#' @param pathExtract Texto com a pasta de trabalho dos arquivos extraídos.
#'
#' @returns Lista com `value` (caminho do layout extraído) e `manifest` vazio.
#'
#' @family Ingestion
#'
#' @seealso \code{\link{IngestionReadLayout}}, \code{\link{IngestionRunStep}}
#'
#' @references
#' Kimball, R. e Caserta, J. (2004). The Data Warehouse ETL Toolkit. Wiley (Extracting).
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' IngestionExtractLayout(run, tableInfo)
#' }
#'
#' @export
IngestionExtractLayout <- function(run, tableInfo, pathInput = IngestionGetPaths()$input,
                                   pathExtract = file.path(targets::tar_path_store(), "extract")){

  ## ZIP do lote da tabela no mes de referencia
  zipPath <- file.path(pathInput, IngestionNameZipFile(tableInfo$BATCH_NUM, run$data_referencia))

  ## Extrai o layout: nome iniciado pelo codigo da tabela e contendo layout
  layoutPath <- IngestionExtractZipEntry(
    zipPath = zipPath,
    entryPattern = sprintf("^%s.*layout", tableInfo$TABLE_CODE),
    pathExtract = pathExtract
  )

  list(value = layoutPath, manifest = list())
}
####
## Fim
#
