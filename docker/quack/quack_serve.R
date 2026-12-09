#' @title Servidor quack de teste (catálogos im e dk)
#'
#' @description
#' Inicia uma instância do DuckDB e a publica pelo protocolo quack, como os servidores
#' que atendem os catálogos `im` (em memória) e `dk` (arquivo nativo) no servidor de
#' processamento.
#'
#' @details
#' Chamado pelo `docker/quack/iniciar_ludu.R`, uma vez por catálogo, em segundo plano. Lê as
#' variáveis de ambiente:
#'
#' | Variável | Conteúdo |
#' | --- | --- |
#' | `QUACK_PORT` | porta local do servidor (`9494` para `im`, `9495` para `dk`) |
#' | `QUACK_DBDIR` | arquivo do banco; vazio para instância em memória |
#' | `QUACK_SERVER_TOKEN` | token exigido dos clientes |
#' | `DUCKDB_EXTENSION_DIRECTORY` | pasta das extensões instaladas na imagem |
#'
#' O servidor escuta só em `localhost`, como no servidor de processamento, onde os
#' clientes rodam na mesma máquina. O processo fica ativo até o contêiner parar.
#'
#' @references
#' DuckDB quack extension. \url{https://github.com/duckdb/duckdb-quack}
#'
#' @md
#'
#' @author
#' {{< include /authors/authors.qmd >}}

# Instancia do DuckDB: arquivo nativo ou memoria
pathDatabase <- Sys.getenv("QUACK_DBDIR", ":memory:")
quackConnection <- DBI::dbConnect(duckdb::duckdb(
  dbdir = if(nzchar(pathDatabase)) pathDatabase else ":memory:",
  config = list(
    home_directory = Sys.getenv("DUCKDB_HOME_DIRECTORY"),
    extension_directory = Sys.getenv("DUCKDB_EXTENSION_DIRECTORY")
  )
))

# Extensoes usadas pelo SQL que pode ser executado no servidor
invisible(lapply(c("LOAD quack", "LOAD encodings"), function(sqlLoad) DBI::dbExecute(quackConnection, sqlLoad)))

# Publica a instancia na porta local, com o token dos clientes em literal SQL
DBI::dbGetQuery(quackConnection, sprintf(
  "CALL quack_serve('quack:localhost:%s', token = '%s')",
  Sys.getenv("QUACK_PORT"),
  gsub("'", "''", Sys.getenv("QUACK_SERVER_TOKEN"), fixed = TRUE)
))
message(sprintf("Servidor quack ativo na porta %s.", Sys.getenv("QUACK_PORT")))

# Mantem o processo ativo enquanto o conteiner estiver em execucao
Sys.sleep(.Machine$integer.max)
