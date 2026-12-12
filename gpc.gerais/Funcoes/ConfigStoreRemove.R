#' @title Apagar uma chave do armazenamento da configuração
#'
#' @usage
#' ConfigStoreRemove(configKey)
#'
#' @description
#' Apaga uma chave do armazenamento chave-valor da configuração pela ferramenta definida
#' na variável de ambiente `R_DB_KEY_VALUE` e devolve quantas chaves foram apagadas.
#'
#' @details
#' É o roteador da remoção. Recebe a chave já normalizada.
#'
#' | `R_DB_KEY_VALUE` | Função chamada |
#' | --- | --- |
#' | `duckdb` | \code{\link{ConfigStoreRemoveDuckdb}} |
#' | `valkey` | \code{\link{ConfigStoreRemoveValkey}} |
#' | outro valor ou ausente | erro com `cli_abort()` |
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(ConfigStoreRemove, code = FALSE), "ConfigStoreRemove")`
#'
#' @param configKey Texto escalar com a chave já normalizada em snake_case.
#'
#' @return Número de chaves apagadas: 1 se a chave existia, 0 se não existia.
#'
#' @seealso \code{\link{ConfigDel}}, \code{\link{ConfigStoreRemoveDuckdb}},
#'   \code{\link{ConfigStoreRemoveValkey}}
#'
#' @references
#' Gamma, E., Helm, R., Johnson, R. e Vlissides, J. (1994). Design Patterns: Elements of
#' Reusable Object-Oriented Software. Addison-Wesley. Padrão Strategy.
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' ConfigStoreRemove("meses_perfil")
#' }
#'
#' @keywords internal
ConfigStoreRemove <- function(configKey){

  ## Apaga pela ferramenta definida em R_DB_KEY_VALUE
  deletedRows <- switch(
    Sys.getenv("R_DB_KEY_VALUE"),
    duckdb = ConfigStoreRemoveDuckdb(configKey),
    valkey = ConfigStoreRemoveValkey(configKey),
    cli_abort("R_DB_KEY_VALUE deve ser duckdb ou valkey.")
  )

  # Retorna o numero de chaves apagadas: 1 se existia, 0 se nao
  return(deletedRows)
}
####
## Fim
#
