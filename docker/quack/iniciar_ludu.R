#' @title Inicialização do contêiner de processamento de teste
#'
#' @description
#' Inicia os dois servidores quack de teste (`im` e `dk`), espera que respondam e mantém o
#' contêiner ativo.
#'
#' @details
#' Ponto de entrada da imagem de `docker/Dockerfile`.
#'
#' 1. Inicia em segundo plano o servidor do catálogo `im` (em memória, porta 9494) e o do
#'     catálogo `dk` (arquivo `/soft/bdq/quack/dk.duckdb`, porta 9495), cada um pelo
#'     `quack_serve.R`.
#' 1. Espera até 60 segundos que as duas portas aceitem conexão; sem resposta, encerra
#'     com erro e mostra os logs dos servidores.
#' 1. Mantém o processo ativo; os comandos do teste rodam por `docker compose exec`.
#'
#' Os logs dos servidores ficam em `/soft/bdq/quack/<catalogo>.log`.
#'
#' @references
#' DuckDB quack extension. \url{https://github.com/duckdb/duckdb-quack}
#'
#' @md
#'
#' @author
#' {{< include /docs/authors.qmd >}}

# Catalogos servidos: porta e arquivo do banco (vazio para memoria)
pathQuack <- "/soft/bdq/quack"
quackServers <- data.frame(
  catalog = c("im", "dk"),
  port = c(9494L, 9495L),
  dbdir = c("", file.path(pathQuack, "dk.duckdb"))
)
dir.create(pathQuack, recursive = TRUE, showWarnings = FALSE)

# Inicia cada servidor em segundo plano, com o log na pasta do quack
invisible(Map(function(catalogName, portNumber, pathDbdir) {
  system2(
    "Rscript", "/opt/gi/quack_serve.R",
    stdout = file.path(pathQuack, paste0(catalogName, ".log")),
    stderr = file.path(pathQuack, paste0(catalogName, ".log")),
    env = c(sprintf("QUACK_PORT=%d", portNumber), sprintf("QUACK_DBDIR=%s", pathDbdir)),
    wait = FALSE
  )
}, quackServers$catalog, quackServers$port, quackServers$dbdir))

# Espera as duas portas aceitarem conexao, por ate 60 tentativas de 1 segundo
serversReady <- Find(function(attemptNumber) {
  Sys.sleep(1)
  all(vapply(quackServers$port, function(portNumber) {
    tryCatch({
      close(socketConnection("127.0.0.1", portNumber, open = "r+", timeout = 1))
      TRUE
    }, error = function(socketError) FALSE, warning = function(socketWarning) FALSE)
  }, logical(1)))
}, seq_len(60))

# Sem resposta, mostra os logs e encerra com erro
if (is.null(serversReady)) {
  invisible(lapply(file.path(pathQuack, paste0(quackServers$catalog, ".log")), function(pathLog) {
    message(paste(readLines(pathLog, warn = FALSE), collapse = "\n"))
  }))
  stop("Servidores quack sem resposta nas portas 9494 e 9495.", call. = FALSE)
}
message("Servidores quack ativos: im na porta 9494 e dk na porta 9495.")

# Mantem o conteiner ativo enquanto os servidores atendem
Sys.sleep(.Machine$integer.max)
