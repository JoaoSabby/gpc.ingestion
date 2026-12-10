CreatePipelineLock <- function(lockDescription, lockPath){

  ## Valida os argumentos
  if(!is.character(lockDescription) || length(lockDescription) != 1L || !nzchar(lockDescription)){
    cli_abort("{.arg lockDescription} deve ser um texto.", call = caller_env())
  }
  if(!is.character(lockPath) || length(lockPath) != 1L || !nzchar(lockPath)){
    cli_abort("{.arg lockPath} deve ser um caminho.", call = caller_env())
  }

  ## Trava de processo encerrado e liberada; a de processo ativo impede a execucao
  lockFile <- file.path(lockPath, "owner")
  lockLines <- if(file.exists(lockFile)) readLines(lockFile, warn = FALSE) else character(0)
  lockPid <- suppressWarnings(as.integer(lockLines[1L]))
  isStale <- dir.exists(lockPath) && !is.na(lockPid) && !dir.exists(sprintf("/proc/%d", lockPid))
  if(isStale){
    unlink(lockPath, recursive = TRUE)
  }

  ## Criacao atomica da pasta da trava: so um processo consegue cria-la
  dir.create(dirname(lockPath), recursive = TRUE, showWarnings = FALSE)
  if(!dir.create(lockPath, showWarnings = FALSE)){
    cli_abort(c(
      "Outra execucao esta ativa.",
      "i" = "Trava: {.path {lockPath}} ({paste(lockLines, collapse = ' ')})."
    ), call = caller_env())
  }

  ## Registra PID, descricao e instante do dono da trava
  writeLines(
    c(as.character(Sys.getpid()), lockDescription, format(Sys.time(), "%Y-%m-%dT%H:%M:%S%z")),
    lockFile
  )

  lockPath
}
####
## Fim
#
