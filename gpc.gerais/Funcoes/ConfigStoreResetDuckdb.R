#' @title Esvaziar a configuração no DuckDB
#'
#' @usage
#' ConfigStoreResetDuckdb()
#'
#' @description
#' Apaga todas as linhas da tabela `im.main.CT_CONFIG_STORE`, mantendo a sua estrutura.
#'
#' @details
#' Executa o template `duckdb_truncate_CT_CONFIG_STORE.sql` por
#' `DuckdbExecuteTemplate()`, sem tags. A tabela continua existindo, com as colunas e as
#' constraints do DDL.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(ConfigStoreResetDuckdb, code = FALSE), "ConfigStoreResetDuckdb")`
#'
#' @return Retorna invisivelmente (`invisible`) `TRUE`.
#'
#' @seealso \code{\link{ConfigStoreReset}}, \code{\link{ConfigReset}}
#'
#' @references
#' DuckDB. TRUNCATE Statement. \url{https://duckdb.org/docs/stable/sql/statements/delete}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' ConfigStoreResetDuckdb()
#' }
#'
#' @keywords internal
ConfigStoreResetDuckdb <- function(){

  ## Apaga todas as chaves
  DuckdbExecuteTemplate(
    fileTemplate = "duckdb_truncate_CT_CONFIG_STORE.sql"
  )

  # Retorna TRUE: armazenamento vazio
  return(invisible(TRUE))
}
####
## Fim
#
