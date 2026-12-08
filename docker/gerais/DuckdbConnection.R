#' @title Conexão de teste com o DuckDB e os catálogos im, dk, ora e ora_bulk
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
#' | `im` | servidor quack em memória (`quack:localhost:9494`); catálogo padrão |
#' | `dk` | servidor quack com arquivo nativo (`quack:localhost:9495`) |
#' | `ora` | extensão `oracle`, secret do tipo `oracle` |
#' | `ora_bulk` | secret do tipo `oraduck`, usado em `COPY ... (FORMAT ORADUCK)` |
#'
#' Credenciais e endereços vêm das variáveis `ORACLE_HOST`, `ORACLE_PORT`,
#' `ORACLE_SERVICE`, `ORACLE_USER`, `ORACLE_PASSWORD` e `QUACK_SERVER_TOKEN`, definidas
#' pelo compose. As extensões já estão instaladas na imagem e são apenas carregadas.
#'
#' @section Fluxo lógico:
#' 1. Devolve a conexão guardada, se ainda for válida.
#' 1. Abre o DuckDB em memória com a pasta de extensões da imagem.
#' 1. Carrega as extensões, cria os secrets e anexa os quatro catálogos.
#' 1. Define `im` como catálogo padrão e guarda a conexão.
#'
#' @section Funções chamadas:
#' \code{\link[DBI]{dbConnect}}, \code{\link[duckdb]{duckdb}}.
#'
#' @returns Objeto `duckdb_connection` com os catálogos `im`, `dk`, `ora` e `ora_bulk`.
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
#' @importFrom DBI dbConnect dbExecute dbIsValid
#' @importFrom duckdb duckdb
#' @export
DuckdbConnection <- function() {

  # Reaproveita a conexao ativa
  duckdbConnection <- getOption("gi.duckdb_connection")
  if (!is.null(duckdbConnection) && DBI::dbIsValid(duckdbConnection)) {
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

  # Endereco do Oracle no formato usado pelo oraduck
  oracleDsn <- sprintf(
    "%s:%s/%s",
    Sys.getenv("ORACLE_HOST"), Sys.getenv("ORACLE_PORT"), Sys.getenv("ORACLE_SERVICE")
  )

  # Extensoes, secrets e catalogos, na ordem do script de inicializacao do servidor
  startupSql <- c(
    "LOAD quack",
    "LOAD oracle",
    "LOAD oraduck",
    "LOAD encodings",
    sprintf("CREATE SECRET quack_local (TYPE quack, TOKEN '%s')", Sys.getenv("QUACK_SERVER_TOKEN")),
    "ATTACH 'quack:localhost:9494' AS im",
    "ATTACH 'quack:localhost:9495' AS dk",
    sprintf(
      "CREATE SECRET ora_secret (TYPE oracle, HOST '%s', PORT %s, SERVICE '%s', USER '%s', PASSWORD '%s')",
      Sys.getenv("ORACLE_HOST"), Sys.getenv("ORACLE_PORT"), Sys.getenv("ORACLE_SERVICE"),
      Sys.getenv("ORACLE_USER"), Sys.getenv("ORACLE_PASSWORD")
    ),
    "ATTACH '' AS ora (TYPE oracle, SECRET ora_secret)",
    sprintf(
      "CREATE SECRET ora_bulk (TYPE oraduck, USER '%s', PASSWORD '%s', DSN '%s')",
      Sys.getenv("ORACLE_USER"), Sys.getenv("ORACLE_PASSWORD"), oracleDsn
    ),
    "USE im"
  )
  invisible(lapply(startupSql, function(sqlStartup) DBI::dbExecute(duckdbConnection, sqlStartup)))

  # Guarda a conexao para as chamadas seguintes
  options(gi.duckdb_connection = duckdbConnection)
  duckdbConnection
}
####
## Fim
#
