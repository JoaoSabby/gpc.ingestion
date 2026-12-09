#' @title Ler os nomes das colunas do layout
#'
#' @usage
#' IngestionReadLayout(layoutPath)
#'
#' @description
#' `r lifecycle::badge("homologado")`
#'
#' Passo `READ_LAYOUT` (fase Ingestion, etapa Staging). Lê o layout extraído e devolve
#' os nomes das colunas do TXT, na ordem do arquivo.
#'
#' @details
#' O layout é lido pelo DuckDB com cabeçalho e delimitador detectado. A primeira coluna
#' traz o nome de cada campo, um por linha, na ordem dos campos do TXT. Os nomes são
#' aparados e convertidos para maiúsculas, para casar com o dicionário Oracle. Nomes
#' vazios, repetidos ou fora do padrão de identificador Oracle são erro.
#'
#' @section Estrutura da Função:
#' `r flow_embed(flow_view(IngestionReadLayout, prefix = "##", code = FALSE,
#'   narrow = TRUE), "IngestionReadLayout_fluxo")`
#'
#' @section Funções Chamadas:
#' `r flow_embed(flow_view_deps(IngestionReadLayout, max_depth = 2,
#'   show_imports = "packages", lines = FALSE), "IngestionReadLayout_dependencias")`
#'
#' @section Ciclo de Vida:
#' Função em estágio homologado.
#'
#' @param layoutPath Texto com o caminho do layout extraído.
#'
#' @returns Lista com `value` (vetor de caracteres com os nomes das colunas) e
#'   `manifest` vazio.
#'
#' @family Ingestion
#'
#' @seealso \code{\link{IngestionExtractLayout}}, \code{\link{IngestionStageTxt}}
#'
#' @references
#' DuckDB. CSV Import. \url{https://duckdb.org/docs/stable/data/csv/overview}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' IngestionReadLayout("/tmp/extract/tstv01_layout.txt")
#' }
#'
#' @importFrom cli cli_abort
#'
#' @export
IngestionReadLayout <- function(layoutPath){

  ## Le o layout com cabecalho
  layoutData <- DuckdbGetQuery(TemplateRender(
    fileTemplate = "duckdb_select_LAYOUT_FILE.sql",
    tagsTemplate = list(tag_layout_file_path = layoutPath)
  ))

  ## Nomes das colunas na ordem do arquivo, em maiusculas
  columnNames <- toupper(trimws(layoutData[[1L]]))
  columnNames <- columnNames[!is.na(columnNames) & nzchar(columnNames)]

  ## Valida quantidade, repeticao e formato dos nomes
  if(length(columnNames) == 0L){
    cli::cli_abort("Layout sem colunas: {.file {basename(layoutPath)}}.")
  }
  duplicatedNames <- unique(columnNames[duplicated(columnNames)])
  if(length(duplicatedNames) > 0L){
    cli::cli_abort("Colunas repetidas no layout: {.val {duplicatedNames}}.")
  }
  invalidNames <- columnNames[!grepl("^[A-Z][A-Z0-9_#$]*$", columnNames)]
  if(length(invalidNames) > 0L){
    cli::cli_abort("Nomes de coluna inválidos no layout: {.val {invalidNames}}.")
  }

  list(value = columnNames, manifest = list())
}
####
## Fim
#
