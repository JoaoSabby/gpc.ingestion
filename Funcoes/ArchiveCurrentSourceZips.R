ArchiveCurrentSourceZips <- function(dataReferencia, pipelineConfig){

  ## Localiza os ZIPs do mes corrente na entrada

  # Pasta do mes no backup e no nome do ZIP (AAAAMMDD)
  monthFolder <- str_remove_all(as.character(dataReferencia), "-")

  # ZIPs da entrada no padrao de nome do projeto
  zipNames <- list.files(
    path    = pipelineConfig$path_input,
    pattern = pipelineConfig$zip_name_regex
  )

  # Grupos do padrao: 1 = lote, 2 = data de referencia AAAAMMDD
  zipNameParts <- str_match(zipNames, pipelineConfig$zip_name_regex)

  # Somente os ZIPs do mes corrente
  zipNames <- zipNames[zipNameParts[, 3L] == monthFolder]

  # Caminho completo dos ZIPs na entrada
  zipSources <- file.path(pipelineConfig$path_input, zipNames)

  ## Copia os ZIPs para o backup do mes

  # Pasta do mes no backup
  pathBackup <- file.path(pipelineConfig$path_backup, monthFolder)

  # Garante a pasta do mes
  dir.create(
    path         = pathBackup,
    recursive    = TRUE,
    showWarnings = FALSE
  )

  # Caminho das copias
  zipBackups <- file.path(pathBackup, zipNames)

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
  missingZips <- zipNames[!isBackedUp]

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
