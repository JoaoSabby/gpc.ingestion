#' @title Conexão com o Valkey do projeto
#'
#' @usage
#' ValkeyConnection(socketPath = Sys.getenv(
#'   "R_INGESTION_VALKEY_STORE",
#'   "/soft/bdq/data/ufrgs/gpc.ingestion/Cache/valkey/run/valkey.sock"
#' ))
#'
#' @description
#' Devolve a conexão com o servidor Valkey do projeto, pelo socket Unix. A conexão é
#' aberta uma vez por processo R e reaproveitada enquanto o servidor responder.
#'
#' @details
#' A conexão fica guardada na opção `valkeyConnection`, lida por `getOption()`. A cada
#' chamada, a função confere se a conexão guardada ainda responde ao comando `PING` com
#' `PONG`:
#'
#' | Situação | Efeito |
#' | --- | --- |
#' | conexão guardada responde | devolve a conexão guardada |
#' | não há conexão guardada | abre uma nova por `hiredis()` e a guarda |
#' | conexão guardada não responde (ex.: Valkey reiniciado) | abre uma nova e a guarda |
#'
#' O `tryCatch()` em volta do `PING` só converte a falha de uma conexão morta em `FALSE`,
#' para que ela seja aberta de novo. Erro ao abrir a conexão nova é capturado por
#' `try_fetch()` e relançado por `cli_abort()` com o socket, tendo o erro original como
#' causa (`parent`).
#'
#' ::: {.callout-note}
#' As opções de `options()` valem só no processo R que as definiu. Cada worker (por
#' exemplo, do `mirai` ou do `targets`) é outro processo e abre e guarda a própria
#' conexão na primeira chamada.
#' :::
#'
#' Quem usa a conexão chama sempre esta função, sem guardar a conexão em variável (ex.:
#' `ValkeyConnection()$HGETALL("CONFIG_STORE")`).
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(ValkeyConnection, code = FALSE), "ValkeyConnection")`
#'
#' @param socketPath Texto escalar com o caminho do socket Unix do Valkey. O padrão é a
#'   variável de ambiente `R_INGESTION_VALKEY_STORE` ou, se ela não estiver definida,
#'   `/soft/bdq/data/ufrgs/gpc.ingestion/Cache/valkey/run/valkey.sock`. Só é usado quando
#'   uma conexão nova é aberta.
#'
#' @return Objeto `redis_api` do pacote `redux`, conectado ao Valkey, com um método para
#'   cada comando (ex.: `$HSET()`, `$HGETALL()`).
#'
#' @seealso \code{\link[redux]{hiredis}}, \code{\link{ConfigStoreReadValkey}},
#'   \code{\link{ConfigStoreWriteValkey}}, \code{\link{ConfigStoreRemoveValkey}},
#'   \code{\link{ConfigStoreResetValkey}}
#'
#' @references
#' Valkey. PING. \url{https://valkey.io/commands/ping/}
#'
#' Valkey. Documentação oficial. \url{https://valkey.io/topics/}
#'
#' redux: R Bindings to 'hiredis'. \url{https://richfitz.github.io/redux/}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' ValkeyConnection()$PING()
#' }
#'
#' @export
ValkeyConnection <- function(socketPath = Sys.getenv(
  x = "R_VALKEY_STORE",
  unset = "/soft/bdq/data/ufrgs/gpc.valkey/Cache/valkey/run/valkey.sock"
)){

  ## Reaproveita a conexao guardada na sessao

  # Conexao guardada nas chamadas anteriores
  valkeyConnection <- getOption("valkeyConnection")

  # Conexao guardada que ainda responde ao servidor
  isConnectionAlive <- !is.null(valkeyConnection) &&
    isTRUE(tryCatch(
      expr = valkeyConnection$PING() == "PONG",
      error = function(pingError) FALSE
    ))

  # Devolve a conexao guardada quando ela responde
  if(isConnectionAlive){
    return(valkeyConnection)
  }

  ## Conecta ao Valkey pelo socket Unix do projeto; o erro volta com o socket usado
  valkeyConnection <- try_fetch(
    expr = redux::hiredis(
      path = socketPath
    ),
    error = function(valkeyError){
      cli_abort(
        "Falha ao conectar ao Valkey pelo socket {.path {socketPath}}.",
        parent = valkeyError
      )
    }
  )

  ## Guarda a conexao para as chamadas seguintes
  options(valkeyConnection = valkeyConnection)

  # Retorna a conexao com o Valkey
  return(valkeyConnection)
}
####
## Fim
#
