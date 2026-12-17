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
#' atômica no sistema de arquivos. Logo após a criação, o arquivo `pipeline.yaml`,
#' gravado dentro dela, registra o dono com uma linha por chave no formato `CHAVE: valor`:
#' `PROCESS_ID`, `HOST`, `TASK` e `STARTED_AT`. O formato é YAML válido e é lido sem o
#' pacote `yaml`.
#'
#' Antes de criar, a função lê o dono registrado. Quando o `PROCESS_ID` não existe mais em
#' `/proc`, a trava é tratada como abandonada (ingestão encerrada sem liberação) e
#' removida por \code{\link{DirDelete}}. A pasta que recebe a trava é garantida por
#' \code{\link{DirCreate}}; a pasta da trava continua criada por `dir.create()`, que
#' devolve `FALSE` quando ela já existe. Se outra ingestão ativa detém a trava, a função
#' interrompe com erro e mostra o dono.
#'
#' ::: {.callout-note}
#' A liberação é feita pela task com `on.exit(DirDelete(lockPath))`,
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
#' on.exit(DirDelete(lockPath), add = TRUE)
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

  # Arquivo com o dono da trava, uma linha por chave no formato CHAVE: valor
  ownerFile <- file.path(lockPath, "pipeline.yaml")

  # Dono da trava; vazio quando a trava nao existe
  ownerLines <- character(0)

  # Le o dono quando a trava existe
  if(file.exists(ownerFile)){
    ownerLines <- readLines(
      con = ownerFile,
      warn = FALSE
    )
  }

  ## Libera a trava deixada por ingestao encerrada sem liberacao

  # Linha da chave PROCESS_ID
  isProcessIdLine <- startsWith(
    x = ownerLines,
    prefix = "PROCESS_ID: "
  )

  # Valor da chave PROCESS_ID; vazio quando a chave nao existe
  ownerPidText <- stri_replace_first_fixed(
    str = ownerLines[isProcessIdLine],
    pattern = "PROCESS_ID: ",
    replacement = ""
  )

  # Valor da chave PROCESS_ID no formato de PID
  isOwnerPid <- isTRUE(grepl(
    pattern = "^[0-9]+$",
    x = ownerPidText[1L]
  ))

  # PID do processo dono; ausente quando o arquivo nao tem PID valido
  ownerPid <- NA_integer_

  # Converte o PID ja conferido
  if(isOwnerPid){
    ownerPid <- as.integer(ownerPidText[1L])
  }

  # Trava abandonada: o dono esta registrado, mas o processo nao esta mais ativo
  isStaleLock <- !is.na(ownerPid) && !dir.exists(file.path("/proc", ownerPid))

  # Remove a trava abandonada
  if(isStaleLock){
    DirDelete(lockPath)
  }

  ## Cria a trava de forma atomica

  # Garante a pasta que recebe a trava
  DirCreate(dirname(lockPath))

  # Cria a pasta da trava; somente um processo consegue cria-la
  isLockCreated <- dir.create(
    path = lockPath,
    showWarnings = FALSE
  )

  # Descricao do dono atual, exibida quando a trava ja existe
  ownerDescription <- str_flatten(
    string = ownerLines,
    collapse = "; "
  )

  # Interrompe quando outra ingestao detem a trava
  if(!isLockCreated){
    cli_abort(
      "Outra ingestão está em execução, trava {.path {lockPath}}: {ownerDescription}.",
      call = caller_env()
    )
  }

  ## Registra o dono da trava

  # Instante da criacao no padrao ISO 8601, com o fuso
  startedAt <- format_ISO8601(
    x = Sys.time(),
    usetz = TRUE
  )

  # Linhas CHAVE: valor com o processo, a maquina, a task e o instante da criacao
  ownerLines <- c(
    paste0("PROCESS_ID: ", Sys.getpid()),
    paste0("HOST: ", Sys.info()[["nodename"]]),
    paste0("TASK: ", lockDescription),
    paste0("STARTED_AT: ", startedAt)
  )

  # Grava o dono dentro da pasta da trava
  writeLines(
    text = ownerLines,
    con = ownerFile
  )

  # Retorna o caminho da trava, liberada pela task ao final da ingestao
  return(lockPath)
}
####
## Fim
#
