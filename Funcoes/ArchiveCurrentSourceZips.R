ArchiveCurrentSourceZips <- function(dataReferencia, pipelineConfig){

  ## ZIPs do mes na entrada
  zipNames <- list.files(pipelineConfig$path_input, pattern = pipelineConfig$zip_name_regex)
  zipDates <- sub(pipelineConfig$zip_name_regex, "\\2", zipNames)
  zipNames <- zipNames[zipDates == format(dataReferencia, "%Y%m%d")]
  zipSources <- file.path(pipelineConfig$path_input, zipNames)

  ## Copia para o backup do mes e confere o tamanho de cada copia
  pathBackup <- file.path(pipelineConfig$path_backup, format(dataReferencia, "%Y%m%d"))
  dir.create(pathBackup, recursive = TRUE, showWarnings = FALSE)
  zipBackups <- file.path(pathBackup, zipNames)
  file.copy(zipSources, zipBackups, overwrite = TRUE, copy.date = TRUE)
  isBackedUp <- file.exists(zipBackups) & file.size(zipBackups) == file.size(zipSources)
  if(!all(isBackedUp)){
    cli_abort(
      "Backup incompleto em {.path {pathBackup}}: {.file {zipNames[!isBackedUp]}}.",
      call = caller_env()
    )
  }

  ## Remove da entrada os ZIPs ja guardados
  unlink(zipSources)

  invisible(zipBackups)
}
####
## Fim
#
