CreatePipelineLock <- function(lockDescription, lockFile){

  ## Valida os argumentos
  if(!is.character(lockDescription) || length(lockDescription) != 1L || !nzchar(lockDescription)){
    cli_abort("{.arg lockDescription} deve ser um texto.", call = caller_env())
  }
  if(!is.character(lockFile) || length(lockFile) != 1L || !nzchar(lockFile)){
    cli_abort("{.arg lockFile} deve ser um caminho.", call = caller_env())
  }

  ## Trava existente de processo ativo impede a execucao
  if(file.exists(lockFile)){
    lockLines <- readLines(lockFile, warn = FALSE)
    lockPid <- suppressWarnings(as.integer(lockLines[1L]))
    isActive <- !is.na(lockPid) && dir.exists(sprintf("/proc/%d", lockPid))
    if(isActive){
      cli_abort(c(
        "Outra execucao esta ativa (PID {lockPid}).",
        "i" = "Trava: {.path {lockFile}} ({lockLines[2L]})."
      ), call = caller_env())
    }
    unlink(lockFile)
  }

  ## Grava PID, descricao e instante da trava
  dir.create(dirname(lockFile), recursive = TRUE, showWarnings = FALSE)
  writeLines(
    c(as.character(Sys.getpid()), lockDescription, format(Sys.time(), "%Y-%m-%dT%H:%M:%S%z")),
    lockFile
  )

  lockFile
}
####
## Fim
#
