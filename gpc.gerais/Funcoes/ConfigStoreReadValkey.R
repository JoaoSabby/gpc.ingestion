#' @title Ler a configuração gravada no Valkey
#'
#' @usage
#' ConfigStoreReadValkey()
#'
#' @description
#' Lê todos os campos do hash `CONFIG_STORE` no Valkey e devolve o valor de cada chave
#' com a classe original, numa lista nomeada pela chave.
#'
#' @details
#' No Valkey, cada chave da configuração é um campo do hash `CONFIG_STORE`, e o valor é o
#' objeto R serializado por `object_to_bin()` do pacote `redux`.
#'
#' O comando `HGETALL`, pela conexão de \code{\link{ValkeyConnection}}, devolve uma lista
#' que alterna campo e valor. As posições ímpares são as chaves e as pares, os valores:
#' \deqn{\mathrm{HGETALL} = (k_1, v_1, k_2, v_2, \ldots, k_n, v_n)}
#' Cada valor volta ao objeto original por `bin_to_object()`.
#'
#' ::: {.callout-note}
#' Hash inexistente responde como hash vazio, e a função devolve lista vazia.
#' :::
#'
#' O erro do Valkey no comando é capturado por \code{try_fetch()} e relançado por
#' \code{cli_abort()} com o hash, tendo o erro original como causa (\code{parent}).
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(ConfigStoreReadValkey, code = FALSE), "ConfigStoreReadValkey")`
#'
#' @return Lista nomeada pela chave, com o valor de cada chave. Hash vazio ou
#'   inexistente devolve lista vazia.
#'
#' @seealso \code{\link{ConfigStoreRead}}, \code{\link{ConfigStoreWriteValkey}},
#'   \code{\link{ValkeyConnection}}, \code{\link[redux]{bin_to_object}}
#'
#' @references
#' Valkey. HGETALL. \url{https://valkey.io/commands/hgetall/}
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
#' ConfigStoreReadValkey()
#' }
#'
#' @keywords internal
ConfigStoreReadValkey <- function(){

  ## Le todos os campos do hash; a resposta alterna chave e valor
  hashContent <- try_fetch(
    expr = ValkeyConnection()$HGETALL("CONFIG_STORE"),
    error = function(valkeyError){
      cli_abort(
        "Falha ao ler a configuração no Valkey, hash CONFIG_STORE.",
        parent = valkeyError
      )
    }
  )

  # Posicoes das chaves na resposta
  isKeyPosition <- seq_along(hashContent) %% 2L == 1L

  ## Converte cada valor ao objeto original
  configValues <- map(
    .x = hashContent[!isKeyPosition],
    .f = bin_to_object
  )

  ## Nomeia cada valor pela chave

  # Chaves da resposta, na ordem dos valores
  configKeys <- unlist(hashContent[isKeyPosition])

  # Lista de valores nomeada pela chave
  configList <- set_names(
    x = configValues,
    nm = configKeys
  )

  # Retorna a lista de valores nomeada pela chave
  return(configList)
}
####
## Fim
#
