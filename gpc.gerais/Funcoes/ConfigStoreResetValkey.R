#' @title Esvaziar a configuração no Valkey
#'
#' @usage
#' ConfigStoreResetValkey()
#'
#' @description
#' Apaga o hash `CONFIG_STORE` no Valkey, com todas as chaves da configuração.
#'
#' @details
#' Usa o comando `DEL` na conexão de \code{\link{ValkeyConnection}}. Hash inexistente não
#' gera erro. Depois da operação, \code{\link{ConfigStoreReadValkey}} devolve lista vazia.
#'
#' O erro do Valkey no comando é capturado por \code{try_fetch()} e relançado por
#' \code{cli_abort()} com o hash, tendo o erro original como causa (\code{parent}).
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(ConfigStoreResetValkey, code = FALSE), "ConfigStoreResetValkey")`
#'
#' @return Retorna invisivelmente (`invisible`) `TRUE`.
#'
#' @seealso \code{\link{ConfigStoreReset}}, \code{\link{ConfigReset}},
#'   \code{\link{ValkeyConnection}}
#'
#' @references
#' Valkey. DEL. \url{https://valkey.io/commands/del/}
#'
#' redux: R Bindings to 'hiredis'. \url{https://richfitz.github.io/redux/}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' ConfigStoreResetValkey()
#' }
#'
#' @keywords internal
ConfigStoreResetValkey <- function(){

  ## Apaga o hash com todas as chaves
  try_fetch(
    expr = ValkeyConnection()$DEL("CONFIG_STORE"),
    error = function(valkeyError){
      cli_abort(
        "Falha ao apagar as configurações no Valkey, hash CONFIG_STORE.",
        parent = valkeyError
      )
    }
  )

  # Retorna TRUE: armazenamento vazio
  return(invisible(TRUE))
}
####
## Fim
#
