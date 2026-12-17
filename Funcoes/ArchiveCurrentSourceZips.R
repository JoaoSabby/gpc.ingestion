#' @title Arquivar no backup os ZIPs do mês corrente
#'
#' @usage
#' ArchiveCurrentSourceZips(zipFilesTable)
#'
#' @description
#' Copia para a pasta de backup do mês os ZIPs de origem do mês corrente, confere as
#' cópias e só então remove os originais da pasta de entrada.
#'
#' @details
#' Os ZIPs do mês são os de `zipFilesTable` com `DATA_REFERENCIA` igual a
#' `ConfigGet("data_referencia")`. A pasta de destino é
#' `<path_backup>/<AAAAMMDD>`, criada quando ausente por \code{\link{DirCreate}}. A cópia preserva a data dos
#' arquivos e sobrescreve uma cópia anterior.
#'
#' Cada cópia é conferida por existência e tamanho em bytes. Se alguma falhar, a
#' função interrompe com erro e não remove nenhum original, de modo que a entrada
#' continua íntegra para uma nova execução. Os originais são removidos por
#' `file_delete()` do pacote `fs`, que interrompe quando não consegue apagar.
#'
#' ::: {.callout-important}
#' A `IngestCurrent` só chama esta função quando nenhuma tabela terminou em falha.
#' :::
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(ArchiveCurrentSourceZips, code = FALSE), "ArchiveCurrentSourceZips")`
#'
#' @param zipFilesTable `tibble` dos ZIPs da entrada, montado por
#'   \code{\link{GenerateZipFilesTable}}, com as colunas `SOURCE_ZIP` (caminho completo)
#'   e `DATA_REFERENCIA` (`Date`).
#'
#' @return Vetor de caracteres com o caminho completo de cada cópia no backup.
#'
#' @seealso \code{\link{IngestCurrent}}, \code{\link{GenerateZipFilesTable}}
#'
#' @references
#' R Core Team. Função `file.copy` do pacote base.
#' \url{https://stat.ethz.ch/R-manual/R-devel/library/base/html/files.html}
#'
#' fs: Cross-Platform File System Operations Based on libuv. \url{https://fs.r-lib.org/}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' zipBackups <- ArchiveCurrentSourceZips(zipFilesTable)
#' }
#'
#' @export
ArchiveCurrentSourceZips <- function(zipFilesTable){

  ## Localiza os ZIPs do mes corrente na entrada
  zipSources <- zipFilesTable |>
    filter(DATA_REFERENCIA == ConfigGet("data_referencia")) |>
    pull(SOURCE_ZIP)

  ## Copia os ZIPs para o backup do mes

  # Pasta do mes no backup (AAAAMMDD)
  pathBackup <- file.path(
    ConfigGet("path_backup"),
    str_remove_all(
      string = ConfigGet("data_referencia_edit"),
      pattern = "-"
    )
  )

  # Garante a pasta do mes
  DirCreate(pathBackup)

  # Caminho das copias
  zipBackups <- file.path(pathBackup, basename(zipSources))

  # Copia preservando a data dos arquivos
  file.copy(
    from = zipSources,
    to = zipBackups,
    overwrite = TRUE,
    copy.date = TRUE
  )

  ## Confere as copias

  # Copia existente e com o mesmo tamanho do original
  isBackedUp <- file.exists(zipBackups) & file.size(zipBackups) == file.size(zipSources)

  # ZIPs sem copia conferida
  missingZips <- basename(zipSources[!isBackedUp])

  # Interrompe sem remover nada quando alguma copia falhou
  if(length(missingZips) > 0L){
    cli_abort(
      "Backup incompleto em {.path {pathBackup}}: {.file {missingZips}}.",
      call = caller_env()
    )
  }

  ## Remove da entrada os ZIPs ja guardados; falha na remocao interrompe
  file_delete(zipSources)

  # Retorna o caminho das copias no backup
  return(zipBackups)
}
####
## Fim
#
