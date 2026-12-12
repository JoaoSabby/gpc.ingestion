#' @title Ler o valor de uma chave de configuração
#'
#' @usage
#' ConfigGet(configKey)
#'
#' @description
#' Devolve o valor gravado na chave `configKey` do armazenamento chave-valor da
#' configuração. Chave inexistente ou inválida devolve `NULL`.
#'
#' @details
#' A chave é normalizada por \code{\link{ConfigNormalizeName}}. Quando a normalização
#' falha, a função devolve `NULL` sem consultar o armazenamento. Caso contrário, lê todas
#' as chaves por \code{\link{ConfigStoreRead}} e extrai a pedida com `[[`.
#'
#' O valor volta como foi gravado: vetor primitivo na sua classe original, ou o objeto
#' desserializado (lista, data, fator, tibble e outros).
#'
#' ::: {.callout-note}
#' Cada chamada lê o armazenamento inteiro. O custo cresce com o número de chaves
#' gravadas, \eqn{O(n)}.
#' :::
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(ConfigGet, code = FALSE), "ConfigGet")`
#'
#' @param configKey Texto escalar com o nome da chave, normalizado para snake_case sem
#'   acentos antes da leitura.
#'
#' @return O valor gravado na chave, com a classe original, ou `NULL` quando a chave não
#'   existe ou é inválida.
#'
#' @seealso \code{\link{ConfigSet}}, \code{\link{ConfigList}},
#'   \code{\link{ConfigNormalizeName}}, \code{\link{ConfigStoreRead}}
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
#' ConfigSet("data_referencia", as.Date("2026-12-01"))
#' ConfigGet("Data Referencia")
#' ConfigGet("chave_inexistente")
#' }
#'
#' @export
ConfigGet <- function(configKey){

  ## Normaliza a chave para snake_case
  configKey <- ConfigNormalizeName(configKey)

  # Chave invalida nao existe no armazenamento e devolve NULL
  if(is.na(configKey)){
    return(NULL)
  }

  ## Le o valor da chave; chave inexistente devolve NULL
  configValue <- ConfigStoreRead()[[configKey]]

  # Retorna o valor da chave
  return(configValue)
}
####
## Fim
#
