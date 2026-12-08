#' @title Extrair um arquivo do ZIP mensal
#'
#' @usage
#' IngestionExtractZipEntry(zipPath, entryPattern, pathExtract)
#'
#' @description
#' Localiza no ZIP o único arquivo cujo nome atende ao padrão informado e o extrai para
#' a pasta de trabalho.
#'
#' @param zipPath Texto com o caminho do ZIP.
#' @param entryPattern Texto com a expressão regular aplicada, sem distinção entre
#'   maiúsculas e minúsculas, ao nome do arquivo dentro do ZIP (sem pastas).
#' @param pathExtract Texto com a pasta de destino; é criada se não existir.
#'
#' @details
#' Usa o pacote `zip`, que lê ZIPs grandes (ZIP64). Nenhum ou mais de um arquivo
#' compatível com o padrão é erro, assim como um ZIP corrompido; o erro é registrado no
#' passo que chamou a função. Arquivos já extraídos são sobrescritos, o que permite
#' repetir o passo.
#'
#' @section Fluxo lógico:
#' 1. Confere a existência do ZIP.
#' 1. Lista o conteúdo e localiza o arquivo pelo padrão.
#' 1. Extrai o arquivo sem a estrutura de pastas.
#'
#' @section Estrutura da função:
#' `r flow_embed(
#'   flow_view(IngestionExtractZipEntry, prefix = "#", code = FALSE, narrow = TRUE),
#'   "IngestionExtractZipEntry_fluxo"
#' )`
#'
#' @section Funções chamadas:
#' `r flow_embed(
#'   flow_view_deps(
#'     IngestionExtractZipEntry, max_depth = 2, show_imports = "packages", lines = FALSE
#'   ),
#'   "IngestionExtractZipEntry_dependencias"
#' )`
#'
#' @returns Texto com o caminho do arquivo extraído.
#'
#' @examples
#' \dontrun{
#' IngestionExtractZipEntry("/tmp/bdqv01_20260901.zip", "^tstv01\\.txt$", "/tmp/extract")
#' }
#'
#' @seealso \code{\link{IngestionExtractTxt}}, \code{\link{IngestionExtractLayout}}
#'
#' @references
#' zip: Cross-Platform 'zip' Compression. \url{https://r-lib.github.io/zip/}
#'
#' @importFrom cli cli_abort
#' @export
IngestionExtractZipEntry <- function(zipPath, entryPattern, pathExtract) {

  # Confere a existencia do ZIP
  if (!file.exists(zipPath)) {
    cli::cli_abort("ZIP inexistente: {.path {zipPath}}.")
  }

  # Localiza o unico arquivo compativel com o padrao
  zipEntries <- zip::zip_list(zipPath)$filename
  matchedEntries <- zipEntries[grepl(entryPattern, basename(zipEntries), ignore.case = TRUE)]
  if (length(matchedEntries) != 1L) {
    cli::cli_abort(c(
      "Esperado 1 arquivo com o padrão {.val {entryPattern}} em {.file {basename(zipPath)}}.",
      "x" = "Encontrados: {length(matchedEntries)}."
    ))
  }

  # Extrai o arquivo sem a estrutura de pastas do ZIP
  dir.create(pathExtract, recursive = TRUE, showWarnings = FALSE)
  zip::unzip(zipPath, files = matchedEntries, exdir = pathExtract, junkpaths = TRUE)

  file.path(pathExtract, basename(matchedEntries))
}
####
## Fim
#
