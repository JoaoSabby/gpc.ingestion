#' @title Criar a trava da ingestão
#'
#' @usage
#' CreateIngestionLock(lockDescription, lockPath)
#'
#' @description
#' Cria, de forma atômica, a trava que impede duas ingestões simultâneas e registra nela
#' o processo dono.
#'
#' @details
#' A trava é uma pasta: `dir.create()` só tem sucesso para um processo, o que a torna
#' atômica no sistema de arquivos. Dentro dela, o arquivo `owner` guarda o PID, a
#' descrição da task e o instante da criação.
#'
#' Antes de criar, a função lê o dono registrado. Quando o PID não existe mais em
#' `/proc`, a trava é tratada como abandonada (ingestão encerrada sem liberação) e
#' removida. Se outra ingestão ativa detém a trava, a função interrompe com erro e
#' mostra o dono.
#'
#' ::: {.callout-note}
#' A liberação é feita pela task com `on.exit(unlink(lockPath, recursive = TRUE))`,
#' logo após a criação.
#' :::
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(CreateIngestionLock, code = FALSE), "CreateIngestionLock")`
#'
#' @param lockDescription Texto escalar não vazio com a descrição da task dona
#'   (por exemplo, `"IngestCurrent"`).
#' @param lockPath Texto escalar não vazio com o caminho da pasta da trava.
#'
#' @return Texto com o caminho da trava criada.
#'
#' @seealso \code{\link{IngestCurrent}}
#'
#' @references
#' The Open Group (2018). POSIX.1-2017: mkdir.
#' \url{https://pubs.opengroup.org/onlinepubs/9699919799/functions/mkdir.html}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' lockPath <- CreateIngestionLock(
#'   lockDescription = "IngestCurrent",
#'   lockPath = "/soft/bdq/data/ufrgs/gpc.ingestion/pipeline.lock"
#' )
#' on.exit(unlink(lockPath, recursive = TRUE), add = TRUE)
#' }
#'
#' @export
CreateIngestionLock <- function(lockDescription, lockPath){

  ## Valida os argumentos

  # Interrompe quando a descricao da task nao e um texto
  if(!is_string(lockDescription) || !nzchar(lockDescription)){
    cli_abort("{.arg lockDescription} deve ser um texto.", call = caller_env())
  }

  # Interrompe quando o caminho da trava nao e um texto
  if(!is_string(lockPath) || !nzchar(lockPath)){
    cli_abort("{.arg lockPath} deve ser um caminho.", call = caller_env())
  }

  ## Le o dono registrado na trava

  # Arquivo com o dono da trava
  ownerFile <- file.path(lockPath, "owner")

  # Dono da trava; vazio quando a trava nao existe
  ownerLines <- character(0)

  # Le o dono quando a trava existe
  if(file.exists(ownerFile)){
    ownerLines <- readLines(ownerFile, warn = FALSE)
  }

  ## Libera a trava deixada por ingestao encerrada sem liberacao

  # Primeira linha do arquivo no formato de PID
  isOwnerPid <- isTRUE(grepl("^[0-9]+$", ownerLines[1L]))

  # PID do processo dono; ausente quando o arquivo nao tem PID valido
  ownerPid <- NA_integer_

  # Converte o PID ja conferido
  if(isOwnerPid){
    ownerPid <- as.integer(ownerLines[1L])
  }

  # Trava abandonada: o dono esta registrado, mas o processo nao esta mais ativo
  isStaleLock <- !is.na(ownerPid) && !dir.exists(file.path("/proc", ownerPid))

  # Remove a trava abandonada
  if(isStaleLock){
    unlink(lockPath, recursive = TRUE)
  }

  ## Cria a trava de forma atomica

  # Garante a pasta que recebe a trava
  dir.create(
    path         = dirname(lockPath),
    showWarnings = FALSE,
    recursive    = TRUE
  )

  # Cria a pasta da trava; somente um processo consegue cria-la
  isLockCreated <- dir.create(
    path         = lockPath,
    showWarnings = FALSE
  )

  # Descricao do dono atual, exibida quando a trava ja existe
  ownerDescription <- str_flatten(ownerLines, collapse = " ")

  # Interrompe quando outra ingestao detem a trava
  if(!isLockCreated){
    cli_abort(
      "Outra ingestão está em execução, trava {.path {lockPath}}: {ownerDescription}.",
      call = caller_env()
    )
  }

  ## Registra o dono da trava

  # PID do processo, descricao da task e instante da criacao
  writeLines(
    text = c(Sys.getpid(), lockDescription, format_ISO8601(Sys.time(), usetz = TRUE)),
    con  = ownerFile
  )

  # Retorna o caminho da trava, liberada pela task ao final da ingestao
  return(lockPath)
}
####
## Fim
#
