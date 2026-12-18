#' @title Conexão de teste com o DuckDB e os catálogos im, qk, ora e ora_bulk
#'
#' @usage
#' DuckdbConnection()
#'
#' @description
#' Versão de teste da função corporativa de `gpc.gerais`, usada somente no contêiner de
#' `docker/compose.yaml`. Devolve a conexão ativa com o DuckDB ou abre uma nova, com os
#' mesmos catálogos do servidor de processamento.
#'
#' @details
#' A conexão fica guardada na opção `gi.duckdb_connection` e é reaproveitada enquanto
#' for válida. Uma conexão nova é aberta em memória e preparada como no
#' `duckdb_client_startup.sql` do servidor:
#'
#' | Catálogo | Origem |
#' | --- | --- |
#' | `im` | servidor Quack em memória (`quack:localhost:9696`); catálogo padrão |
#' | `qk` | servidor Quack com arquivo nativo (`quack:localhost:9494`) |
#' | `ora` | extensão `oracle`, secret do tipo `oracle` |
#' | `ora_bulk` | secret do tipo `oraduck`, usado em `COPY ... (FORMAT ORADUCK)` |
#'
#' Credenciais e endereços vêm das variáveis `ORACLE_HOST`, `ORACLE_PORT`,
#' `ORACLE_SERVICE`, `ORACLE_USER`, `ORACLE_PASSWORD` e `QUACK_SERVER_TOKEN`, definidas
#' pelo compose. As extensões já estão instaladas na imagem e são apenas carregadas.
#'
#' @section Fluxo lógico:
#' 1. Devolve a conexão guardada, se ainda for válida.
#' 1. Abre o DuckDB em memória com a pasta de extensões da imagem; se a inicialização
#'     falhar, a conexão nova é fechada.
#' 1. Lê as variáveis de ambiente, com as aspas simples dobradas, e valida a porta.
#' 1. Carrega as extensões, cria os secrets e anexa os quatro catálogos.
#' 1. Define `im` como catálogo padrão e guarda a conexão.
#'
#' @section Funções chamadas:
#' \code{\link[DBI]{dbConnect}}, \code{\link[duckdb]{duckdb}}.
#'
#' @returns Objeto `duckdb_connection` com os catálogos `im`, `qk`, `ora` e `ora_bulk`.
#'
#' @examples
#' \dontrun{
#' DBI::dbGetQuery(DuckdbConnection(), "SELECT current_database()")
#' }
#'
#' @seealso \code{\link{DuckdbExecute}}, \code{\link{DuckdbGetQuery}}
#'
#' @references
#' DuckDB quack extension. \url{https://github.com/duckdb/duckdb-quack}
#'
#' DuckDB Oracle extension. \url{https://github.com/cofin/duckdb-oracle}
#'
#' OraDuck. \url{https://github.com/hugues31/oraduck}
#'
#' @importFrom DBI dbConnect dbDisconnect dbExecute dbIsValid
#' @importFrom cli cli_abort
#' @importFrom duckdb duckdb
#' @export
DuckdbConnection <- function(){

  # Reaproveita a conexao ativa
  duckdbConnection <- getOption("gi.duckdb_connection")
  if(!is.null(duckdbConnection) && DBI::dbIsValid(duckdbConnection)){
    return(duckdbConnection)
  }

  # Abre o DuckDB em memoria com as extensoes instaladas na imagem
  duckdbConnection <- DBI::dbConnect(
    duckdb::duckdb(
      dbdir = ":memory:",
      config = list(
        home_directory = Sys.getenv("DUCKDB_HOME_DIRECTORY"),
        extension_directory = Sys.getenv("DUCKDB_EXTENSION_DIRECTORY")
      )
    ),
    timezone_out = "America/Sao_Paulo"
  )

  # Fecha a conexao nova se a inicializacao falhar antes de ela ser guardada
  isReady <- FALSE
  on.exit(if(!isReady) DBI::dbDisconnect(duckdbConnection, shutdown = TRUE), add = TRUE)

  # Valores do ambiente, com as aspas simples dobradas para uso em literais SQL
  envValues <- vapply(
    c("ORACLE_HOST", "ORACLE_PORT", "ORACLE_SERVICE", "ORACLE_USER", "ORACLE_PASSWORD",
      "QUACK_SERVER_TOKEN"),
    function(envName) gsub("'", "''", Sys.getenv(envName), fixed = TRUE),
    character(1)
  )
  if(!grepl("^[0-9]+$", envValues[["ORACLE_PORT"]])){
    cli::cli_abort("{.envvar ORACLE_PORT} deve ser um número de porta.", call = rlang::caller_env())
  }

  # Endereco do Oracle no formato usado pelo oraduck
  oracleDsn <- sprintf(
    "%s:%s/%s",
    envValues[["ORACLE_HOST"]], envValues[["ORACLE_PORT"]], envValues[["ORACLE_SERVICE"]]
  )

  # Extensoes, secrets e catalogos, na ordem do script de inicializacao do servidor
  startupSql <- c(
    "LOAD quack",
    "LOAD oracle",
    "LOAD oraduck",
    "LOAD encodings",
    # json_schema do DuckDB 2.0 vem do repositorio do autor (Query.Farm), nao do community
    "SET allow_extension_repositories = 'allowed'",
    "CREATE EXTENSION REPOSITORY IF NOT EXISTS query_farm WITH PREFIX 'https://duckdb-extensions.query.farm'",
    "LOAD json_schema FROM query_farm",
    sprintf("CREATE SECRET quack_local (TYPE quack, TOKEN '%s')", envValues[["QUACK_SERVER_TOKEN"]]),
    "ATTACH 'quack:localhost:9494' AS dk",
    "ATTACH 'quack:localhost:9696' AS im",
    sprintf(
      "CREATE SECRET ora_secret (TYPE oracle, HOST '%s', PORT %s, SERVICE '%s', USER '%s', PASSWORD '%s')",
      envValues[["ORACLE_HOST"]], envValues[["ORACLE_PORT"]], envValues[["ORACLE_SERVICE"]],
      envValues[["ORACLE_USER"]], envValues[["ORACLE_PASSWORD"]]
    ),
    # Sem limite de tempo por chamada OCI (0 desliga; maximo 3600000); o padrao derruba o
    # MERGE e o perfil com milhoes de linhas
    "SET oracle_call_timeout_ms = 0",
    "ATTACH '' AS ora (TYPE oracle, SECRET ora_secret)",
    sprintf(
      "CREATE SECRET ora_bulk (TYPE oraduck, USER '%s', PASSWORD '%s', DSN '%s')",
      envValues[["ORACLE_USER"]], envValues[["ORACLE_PASSWORD"]], oracleDsn
    ),
    "USE im"
  )
  invisible(lapply(startupSql, function(sqlStartup) DBI::dbExecute(duckdbConnection, sqlStartup)))

  # Guarda a conexao para as chamadas seguintes
  options(gi.duckdb_connection = duckdbConnection)
  isReady <- TRUE
  duckdbConnection
}
####
## Fim
#
