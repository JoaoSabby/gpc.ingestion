#' @title Gravar uma chave da configuração no Valkey
#'
#' @usage
#' ConfigStoreWriteValkey(configKey, configValue)
#'
#' @description
#' Grava ou substitui o campo `configKey` do hash `CONFIG_STORE` no Valkey, com o valor
#' serializado.
#'
#' @details
#' O valor é serializado por `object_to_bin()` do pacote `redux`, qualquer que seja a
#' classe, e gravado pelo comando `HSET` na conexão de \code{\link{ValkeyConnection}}. O
#' `HSET` cria o hash se ele não existir e substitui o campo se ele já existir, numa
#' única operação atômica.
#'
#' O erro do Valkey no comando é capturado por \code{try_fetch()} e relançado por
#' \code{cli_abort()} com a chave, tendo o erro original como causa (\code{parent}).
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(ConfigStoreWriteValkey, code = FALSE), "ConfigStoreWriteValkey")`
#'
#' @param configKey Texto escalar com a chave já normalizada em snake_case.
#' @param configValue Valor a gravar, diferente de `NULL`.
#'
#' @return Retorna invisivelmente (`invisible`) `TRUE`.
#'
#' @seealso \code{\link{ConfigStoreWrite}}, \code{\link{ConfigStoreReadValkey}},
#'   \code{\link{ValkeyConnection}}, \code{\link[redux]{object_to_bin}}
#'
#' @references
#' Valkey. HSET. \url{https://valkey.io/commands/hset/}
#'
#' Valkey. Hashes. \url{https://valkey.io/topics/hashes/}
#'
#' redux: R Bindings to 'hiredis'. \url{https://richfitz.github.io/redux/}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' ConfigStoreWriteValkey(
#'   configKey   = "meses_perfil",
#'   configValue = 12L
#' )
#' }
#'
#' @keywords internal
ConfigStoreWriteValkey <- function(configKey, configValue){

  ## Grava ou substitui a chave no hash, com o valor serializado
  try_fetch(
    expr = ValkeyConnection()$HSET(
      "CONFIG_STORE",
      configKey,
      object_to_bin(configValue)
    ),
    error = function(valkeyError){
      cli_abort(
        "Falha ao gravar a configuração no Valkey, chave {configKey}.",
        parent = valkeyError
      )
    }
  )

  # Retorna TRUE: valor gravado
  return(invisible(TRUE))
}
####
## Fim
#
