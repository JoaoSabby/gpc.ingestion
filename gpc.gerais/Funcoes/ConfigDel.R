#' @title Apagar uma chave de configuração
#'
#' @usage
#' ConfigDel(configKey)
#'
#' @description
#' Apaga a chave `configKey` do armazenamento chave-valor da configuração e informa se ela
#' existia.
#'
#' @details
#' A chave é normalizada por \code{\link{ConfigNormalizeName}}. Chave inválida não existe
#' no armazenamento, então nada é apagado. Chave válida é apagada por
#' \code{\link{ConfigStoreRemove}}, que devolve o número de chaves apagadas (1 ou 0).
#'
#' Depois de apagada, a chave passa a devolver `NULL` em \code{\link{ConfigGet}}.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(ConfigDel, code = FALSE), "ConfigDel")`
#'
#' @param configKey Texto escalar com o nome da chave, normalizado para snake_case sem
#'   acentos antes da remoção.
#'
#' @return Retorna invisivelmente (`invisible`) um lógico escalar: `TRUE` se a chave
#'   existia e foi apagada; `FALSE` se não existia ou é inválida.
#'
#' @seealso \code{\link{ConfigSet}}, \code{\link{ConfigReset}},
#'   \code{\link{ConfigStoreRemove}}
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
#' ConfigSet("meses_perfil", 12L)
#' ConfigDel("meses_perfil")
#' ConfigDel("meses_perfil")
#' }
#'
#' @export
ConfigDel <- function(configKey){

  ## Normaliza a chave para snake_case
  configKey <- ConfigNormalizeName(configKey)

  # Chave invalida nao existe no armazenamento: nada a apagar
  if(is.na(configKey)){
    return(invisible(FALSE))
  }

  ## Apaga a chave e confere se havia linha gravada
  isDeleted <- ConfigStoreRemove(configKey) > 0L

  # Retorna TRUE se a chave existia e foi apagada; FALSE se nao existia
  return(invisible(isDeleted))
}
####
## Fim
#
