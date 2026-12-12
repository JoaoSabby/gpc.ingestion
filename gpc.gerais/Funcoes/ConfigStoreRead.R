#' @title Ler o armazenamento da configuração
#'
#' @usage
#' ConfigStoreRead()
#'
#' @description
#' Lê todas as chaves do armazenamento chave-valor da configuração pela ferramenta
#' definida na variável de ambiente `R_DB_KEY_VALUE`.
#'
#' @details
#' É o roteador da leitura. As funções `Config*` não conhecem a ferramenta de
#' armazenamento: só esta camada escolhe entre as implementações.
#'
#' | `R_DB_KEY_VALUE` | Função chamada | Armazenamento |
#' | --- | --- | --- |
#' | `duckdb` | \code{\link{ConfigStoreReadDuckdb}} | tabela `im.main.CT_CONFIG_STORE` |
#' | `valkey` | \code{\link{ConfigStoreReadValkey}} | hash `CONFIG_STORE` |
#' | outro valor ou ausente | nenhuma | erro com `cli_abort()` |
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(ConfigStoreRead, code = FALSE), "ConfigStoreRead")`
#'
#' @return Lista nomeada pela chave, com o valor de cada chave na classe original.
#'   Armazenamento vazio devolve lista vazia.
#'
#' @seealso \code{\link{ConfigGet}}, \code{\link{ConfigList}},
#'   \code{\link{ConfigStoreReadDuckdb}}, \code{\link{ConfigStoreReadValkey}}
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
#' Sys.setenv(R_DB_KEY_VALUE = "duckdb")
#' ConfigStoreRead()
#' }
#'
#' @keywords internal
ConfigStoreRead <- function(){

  ## Le pela ferramenta definida em R_DB_KEY_VALUE
  configList <- switch(
    Sys.getenv("R_DB_KEY_VALUE"),
    duckdb = ConfigStoreReadDuckdb(),
    valkey = ConfigStoreReadValkey(),
    cli_abort("R_DB_KEY_VALUE deve ser duckdb ou valkey.")
  )

  # Retorna a lista nomeada pela chave
  return(configList)
}
####
## Fim
#
