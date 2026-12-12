#' @title Gravar o valor de uma chave de configuração
#'
#' @usage
#' ConfigSet(configKey, configValue)
#'
#' @description
#' Grava `configValue` na chave `configKey` do armazenamento chave-valor da configuração.
#' Valor `NULL` apaga a chave, pois o que não está gravado é `NULL`.
#'
#' @details
#' A chave é normalizada por \code{\link{ConfigNormalizeName}} antes da gravação, de modo
#' que `"Data Referencia"` e `"data_referencia"` apontam para a mesma chave. A gravação
#' substitui o valor anterior da chave, se houver.
#'
#' | Situação | Efeito | Retorno |
#' | --- | --- | --- |
#' | Chave em branco (texto só com espaços) | erro com `cli_abort()` | nenhum |
#' | `configValue` igual a `NULL` | apaga a chave por \code{\link{ConfigDel}} | `TRUE` |
#' | Chave inválida após a normalização | nada é gravado | `FALSE` |
#' | Chave válida | grava por \code{\link{ConfigStoreWrite}} | `TRUE` |
#'
#' ::: {.callout-note}
#' A ferramenta de armazenamento (DuckDB ou Valkey) é escolhida pela variável de ambiente
#' `R_DB_KEY_VALUE`, dentro de \code{\link{ConfigStoreWrite}}. Esta função não depende
#' dela.
#' :::
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(ConfigSet, code = FALSE), "ConfigSet")`
#'
#' @param configKey Texto escalar com o nome da chave. É convertido para snake_case sem
#'   acentos; precisa resultar em 3 caracteres ou mais e começar por letra.
#' @param configValue Valor a gravar. Vetor primitivo sem atributos (`numeric`,
#'   `integer`, `logical` ou `character`) ou qualquer outro objeto R, gravado
#'   serializado. `NULL` apaga a chave.
#'
#' @return Retorna invisivelmente (`invisible`) um lógico escalar: `TRUE` quando o valor
#'   foi gravado ou quando `configValue` é `NULL` (mesmo que a chave não existisse ou fosse
#'   inválida), e `FALSE` quando a chave é inválida e nada foi gravado.
#'
#' @seealso \code{\link{ConfigGet}}, \code{\link{ConfigDel}}, \code{\link{ConfigLoad}},
#'   \code{\link{ConfigNormalizeName}}, \code{\link{ConfigStoreWrite}}
#'
#' @references
#' Fowler, M. (2002). Patterns of Enterprise Application Architecture. Addison-Wesley.
#' Padrão Registry.
#'
#' snakecase: Convert Strings into any Case.
#' \url{https://tazinho.github.io/snakecase/}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' ConfigSet("data_referencia", as.Date("2026-12-01"))
#' ConfigSet("Meses Perfil", 12L)
#' ConfigSet("meses_perfil", NULL)
#' }
#'
#' @export
ConfigSet <- function(configKey, configValue){

  ## Chave em branco interrompe

  # Chave informada como texto em branco
  isBlankKey <- is_string(configKey) && str_trim(configKey) == ""

  # Interrompe com a chave em branco
  if(isBlankKey){
    cli_abort("A chave da configuração não pode ficar em branco.", call = caller_env())
  }

  ## Valor NULL nao grava: a chave e apagada, pois o que nao esta gravado e NULL
  if(is.null(configValue)){
    ConfigDel(configKey)
    return(invisible(TRUE))
  }

  ## Normaliza a chave para snake_case
  configKey <- ConfigNormalizeName(configKey)

  # Chave invalida nao grava nada
  if(is.na(configKey)){
    return(invisible(FALSE))
  }

  ## Grava o valor no armazenamento da configuracao
  ConfigStoreWrite(
    configKey   = configKey,
    configValue = configValue
  )

  # Retorna TRUE: valor gravado
  return(invisible(TRUE))
}
####
## Fim
#
