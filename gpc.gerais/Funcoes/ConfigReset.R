#' @title Apagar todas as chaves de configuração
#'
#' @usage
#' ConfigReset()
#'
#' @description
#' Esvazia o armazenamento chave-valor da configuração. Toda chave passa a devolver
#' `NULL` em \code{\link{ConfigGet}}.
#'
#' @details
#' Delega a operação a \code{\link{ConfigStoreReset}}, que esvazia a tabela
#' `CT_CONFIG_STORE` no DuckDB ou apaga o hash `CONFIG_STORE` no Valkey, conforme a
#' variável de ambiente `R_DB_KEY_VALUE`.
#'
#' ::: {.callout-warning}
#' A operação não pode ser desfeita: todas as chaves gravadas são perdidas.
#' :::
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(ConfigReset, code = FALSE), "ConfigReset")`
#'
#' @return Retorna invisivelmente (`invisible`) `TRUE`.
#'
#' @seealso \code{\link{ConfigDel}}, \code{\link{ConfigLoad}},
#'   \code{\link{ConfigStoreReset}}
#'
#' @references
#' Fowler, M. (2002). Patterns of Enterprise Application Architecture. Addison-Wesley.
#' Padrão Registry.
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' ConfigReset()
#' ConfigList()
#' }
#'
#' @export
ConfigReset <- function(){

  ## Apaga todas as chaves do armazenamento da configuracao
  ConfigStoreReset()

  # Retorna TRUE: toda chave passa a devolver NULL
  return(invisible(TRUE))
}
####
## Fim
#
