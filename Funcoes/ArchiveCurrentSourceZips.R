ArchiveCurrentSourceZips <- function(zipFilesTable){

  ## Localiza os ZIPs do mes corrente na entrada
  zipSources <- zipFilesTable |>
    filter(DATA_REFERENCIA == ConfigGet("data_referencia")) |>
    pull(SOURCE_ZIP)

  ## Copia os ZIPs para o backup do mes

  # Pasta do mes no backup (AAAAMMDD)
  pathBackup <- file.path(
    ConfigGet("path_backup"),
    str_remove_all(ConfigGet("data_referencia_edit"), "-")
  )

  # Garante a pasta do mes
  dir.create(
    path         = pathBackup,
    recursive    = TRUE,
    showWarnings = FALSE
  )

  # Caminho das copias
  zipBackups <- file.path(pathBackup, basename(zipSources))

  # Copia preservando a data dos arquivos
  file.copy(
    from      = zipSources,
    to        = zipBackups,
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

  ## Remove da entrada os ZIPs ja guardados
  unlink(zipSources)

  # Retorna o caminho das copias no backup
  return(zipBackups)
}
####
## Fim
#
