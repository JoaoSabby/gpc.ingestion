#' @title Apagar uma chave da configuração no DuckDB
#'
#' @usage
#' ConfigStoreRemoveDuckdb(configKey)
#'
#' @description
#' Apaga a linha da chave na tabela `im.main.CT_CONFIG_STORE` e devolve o número de
#' linhas apagadas.
#'
#' @details
#' Executa o template `duckdb_delete_CT_CONFIG_STORE.sql` por `DuckdbExecuteTemplate()`,
#' com a chave na tag `tag_config_key`. A chave entra no SQL como literal; a segurança
#' do texto depende de ela já estar normalizada por \code{\link{ConfigNormalizeName}},
#' que só aceita letras minúsculas, dígitos e sublinhados.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(ConfigStoreRemoveDuckdb, code = FALSE), "ConfigStoreRemoveDuckdb")`
#'
#' @param configKey Texto escalar com a chave já normalizada em snake_case.
#'
#' @return Número de linhas apagadas, devolvido por `DuckdbExecuteTemplate()`: 1 se a
#'   chave existia, 0 se não existia.
#'
#' @seealso \code{\link{ConfigStoreRemove}}, \code{\link{ConfigStoreWriteDuckdb}}
#'
#' @references
#' DuckDB. DELETE Statement. \url{https://duckdb.org/docs/stable/sql/statements/delete}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' ConfigStoreRemoveDuckdb("meses_perfil")
#' }
#'
#' @keywords internal
ConfigStoreRemoveDuckdb <- function(configKey){

  ## Apaga a chave e conta as linhas apagadas
  deletedRows <- DuckdbExecuteTemplate(
    fileTemplate = "duckdb_delete_CT_CONFIG_STORE.sql",
    tagsTemplate = list(tag_config_key = configKey)
  )

  # Retorna o numero de linhas apagadas: 1 se a chave existia, 0 se nao
  return(deletedRows)
}
####
## Fim
#
