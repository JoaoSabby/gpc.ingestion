#' @title Apagar uma chave da configuração no Valkey
#'
#' @usage
#' ConfigStoreRemoveValkey(configKey)
#'
#' @description
#' Apaga o campo `configKey` do hash `CONFIG_STORE` no Valkey e devolve o número de
#' campos apagados.
#'
#' @details
#' Usa o comando `HDEL` na conexão de \code{\link{ValkeyConnection}}. O `HDEL` responde
#' com o número de campos removidos, sem contar os que não existiam. Quando o último
#' campo é apagado, o Valkey remove o hash.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(ConfigStoreRemoveValkey, code = FALSE), "ConfigStoreRemoveValkey")`
#'
#' @param configKey Texto escalar com a chave já normalizada em snake_case.
#'
#' @return Número de chaves apagadas, devolvido pelo `HDEL`: 1 se a chave existia, 0 se
#'   não existia.
#'
#' @seealso \code{\link{ConfigStoreRemove}}, \code{\link{ValkeyConnection}}
#'
#' @references
#' Valkey. HDEL. \url{https://valkey.io/commands/hdel/}
#'
#' redux: R Bindings to 'hiredis'. \url{https://richfitz.github.io/redux/}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' ConfigStoreRemoveValkey("meses_perfil")
#' }
#'
#' @keywords internal
ConfigStoreRemoveValkey <- function(configKey){

  ## Apaga a chave do hash e conta as chaves apagadas
  deletedRows <- ValkeyConnection()$HDEL("CONFIG_STORE", configKey)

  # Retorna o numero de chaves apagadas: 1 se existia, 0 se nao
  return(deletedRows)
}
####
## Fim
#
