#' @title Gravação do ZIP de teste
#'
#' @description
#' Define a função de teste `WriteTestZip(zipPath, zipFiles)`, que grava um ZIP sem
#' estrutura de pastas a partir de uma lista nomeada de linhas por arquivo.
#'
#' @details
#' Os arquivos são gravados com os bytes recebidos (UTF-8 nos TXT, Latin-1 nos layouts)
#' numa pasta temporária, removida ao sair. Devolve, invisível, o caminho do ZIP.
#'
#' @references
#' zip: Cross-Platform zip Compression. https://r-lib.github.io/zip/
#'
#' @md
#'
#' @author
#' {{< include /authors/authors.qmd >}}

WriteTestZip <- function(zipPath, zipFiles){

  ## Grava os arquivos numa pasta temporaria, removida ao sair

  # Pasta temporaria dos arquivos do ZIP
  pathWork <- tempfile("zip_teste_")
  dir.create(pathWork)
  on.exit(unlink(pathWork, recursive = TRUE), add = TRUE)

  # Um arquivo por item da lista, com o nome do item, gravado com os bytes recebidos (UTF-8
  # nos TXT, Latin-1 nos layouts)
  walk2(
    .x = zipFiles,
    .y = names(zipFiles),
    .f = function(fileLines, fileName){
      writeLines(fileLines, file.path(pathWork, fileName), useBytes = TRUE)
    }
  )

  ## Grava o ZIP sem a estrutura de pastas
  zipr(
    zipfile = zipPath,
    files   = file.path(pathWork, names(zipFiles))
  )

  # Retorna o caminho do ZIP gravado
  return(invisible(zipPath))
}
####
## Fim
#
