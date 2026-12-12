#' @title Esvaziar o armazenamento da configuração
#'
#' @usage
#' ConfigStoreReset()
#'
#' @description
#' Apaga todas as chaves do armazenamento chave-valor da configuração pela ferramenta
#' definida na variável de ambiente `R_DB_KEY_VALUE`.
#'
#' @details
#' É o roteador do esvaziamento.
#'
#' | `R_DB_KEY_VALUE` | Função chamada |
#' | --- | --- |
#' | `duckdb` | \code{\link{ConfigStoreResetDuckdb}} |
#' | `valkey` | \code{\link{ConfigStoreResetValkey}} |
#' | outro valor ou ausente | erro com `cli_abort()` |
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(ConfigStoreReset, code = FALSE), "ConfigStoreReset")`
#'
#' @return Retorna invisivelmente (`invisible`) `TRUE`.
#'
#' @seealso \code{\link{ConfigReset}}, \code{\link{ConfigStoreResetDuckdb}},
#'   \code{\link{ConfigStoreResetValkey}}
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
#' ConfigStoreReset()
#' }
#'
#' @keywords internal
ConfigStoreReset <- function(){

  ## Esvazia pela ferramenta definida em R_DB_KEY_VALUE
  switch(
    Sys.getenv("R_DB_KEY_VALUE"),
    duckdb = ConfigStoreResetDuckdb(),
    valkey = ConfigStoreResetValkey(),
    cli_abort("R_DB_KEY_VALUE deve ser duckdb ou valkey.")
  )

  # Retorna TRUE: armazenamento vazio
  return(invisible(TRUE))
}
####
## Fim
#
