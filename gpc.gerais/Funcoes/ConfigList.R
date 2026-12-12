#' @title Listar todas as chaves de configuração
#'
#' @usage
#' ConfigList()
#'
#' @description
#' Devolve todas as chaves gravadas no armazenamento chave-valor da configuração, como
#' uma lista nomeada pela chave.
#'
#' @details
#' Lê o armazenamento por \code{\link{ConfigStoreRead}}. Cada elemento da lista tem o
#' valor da chave com a classe original. A ordem dos elementos é a devolvida pela
#' ferramenta de armazenamento e não é garantida.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(ConfigList, code = FALSE), "ConfigList")`
#'
#' @return Lista nomeada pela chave. Armazenamento vazio devolve lista vazia.
#'
#' @seealso \code{\link{ConfigGet}}, \code{\link{ConfigLoad}},
#'   \code{\link{ConfigStoreRead}}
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
#' str(ConfigList())
#' }
#'
#' @export
ConfigList <- function(){

  ## Le todas as chaves gravadas
  configList <- ConfigStoreRead()

  # Retorna a lista nomeada pela chave; armazenamento vazio devolve lista vazia
  return(configList)
}
####
## Fim
#
