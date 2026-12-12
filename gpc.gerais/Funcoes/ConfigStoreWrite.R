#' @title Gravar uma chave no armazenamento da configuração
#'
#' @usage
#' ConfigStoreWrite(configKey, configValue)
#'
#' @description
#' Grava ou substitui uma chave no armazenamento chave-valor da configuração pela
#' ferramenta definida na variável de ambiente `R_DB_KEY_VALUE`.
#'
#' @details
#' É o roteador da gravação. Recebe a chave já normalizada por
#' \code{\link{ConfigNormalizeName}} e não a confere de novo.
#'
#' | `R_DB_KEY_VALUE` | Função chamada |
#' | --- | --- |
#' | `duckdb` | \code{\link{ConfigStoreWriteDuckdb}} |
#' | `valkey` | \code{\link{ConfigStoreWriteValkey}} |
#' | outro valor ou ausente | erro com `cli_abort()` |
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(ConfigStoreWrite, code = FALSE), "ConfigStoreWrite")`
#'
#' @param configKey Texto escalar com a chave já normalizada em snake_case.
#' @param configValue Valor a gravar, diferente de `NULL`: vetor primitivo ou qualquer
#'   objeto R.
#'
#' @return Retorna invisivelmente (`invisible`) `TRUE`.
#'
#' @seealso \code{\link{ConfigSet}}, \code{\link{ConfigStoreWriteDuckdb}},
#'   \code{\link{ConfigStoreWriteValkey}}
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
#' ConfigStoreWrite(
#'   configKey   = "meses_perfil",
#'   configValue = 12L
#' )
#' }
#'
#' @keywords internal
ConfigStoreWrite <- function(configKey, configValue){

  ## Grava pela ferramenta definida em R_DB_KEY_VALUE
  switch(
    Sys.getenv("R_DB_KEY_VALUE"),
    duckdb = ConfigStoreWriteDuckdb(
      configKey   = configKey,
      configValue = configValue
    ),
    valkey = ConfigStoreWriteValkey(
      configKey   = configKey,
      configValue = configValue
    ),
    cli_abort("R_DB_KEY_VALUE deve ser duckdb ou valkey.")
  )

  # Retorna TRUE: valor gravado
  return(invisible(TRUE))
}
####
## Fim
#
