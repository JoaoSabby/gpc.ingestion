WriteTestZip <- function(zipPath, zipFiles){

  ## Grava os arquivos numa pasta temporaria, removida ao sair

  # Pasta temporaria dos arquivos do ZIP
  pathWork <- tempfile("zip_teste_")
  dir.create(pathWork)
  on.exit(unlink(pathWork, recursive = TRUE), add = TRUE)

  # Um arquivo UTF-8 por item da lista, com o nome do item
  walk2(
    .x = zipFiles,
    .y = names(zipFiles),
    .f = function(fileLines, fileName) writeLines(fileLines, file.path(pathWork, fileName))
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
