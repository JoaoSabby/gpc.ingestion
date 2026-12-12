#' @title Normalizar o nome de uma chave de configuração
#'
#' @usage
#' ConfigNormalizeName(configKey)
#'
#' @description
#' Converte o nome de uma chave de configuração para snake_case sem acentos e confere se
#' o resultado é um nome válido. Nome inválido devolve `NA_character_`.
#'
#' @details
#' A conversão usa `to_snake_case()` do pacote `snakecase`, com a transliteração
#' `"Latin-ASCII"`, que remove acentos (ex.: `"Data Referência"` vira
#' `"data_referencia"`). O resultado é válido quando atende às duas regras:
#'
#' | Regra | Conferência |
#' | --- | --- |
#' | Comprimento | 3 caracteres ou mais |
#' | Forma | expressão regular `^[a-z][a-z0-9]*(_[a-z0-9]+)*$` |
#'
#' A forma exige início por letra, só letras minúsculas, dígitos e sublinhados, sem
#' sublinhado no início, no fim ou repetido.
#'
#' Entrada que não é texto escalar não ausente (`NULL`, `NA`, vetor de comprimento
#' diferente de 1, número) devolve `NA_character_` sem conversão.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(ConfigNormalizeName, code = FALSE), "ConfigNormalizeName")`
#'
#' @param configKey Nome da chave. Espera-se texto escalar não ausente; qualquer outro
#'   valor é tratado como inválido.
#'
#' @return Texto escalar com a chave normalizada, ou `NA_character_` quando a entrada ou
#'   o resultado da conversão é inválido.
#'
#' @seealso \code{\link{ConfigSet}}, \code{\link{ConfigGet}}, \code{\link{ConfigDel}},
#'   \code{\link[snakecase]{to_snake_case}}, \code{\link[rlang]{is_string}}
#'
#' @references
#' snakecase: Convert Strings into any Case.
#' \url{https://tazinho.github.io/snakecase/}
#'
#' Unicode Consortium. ICU Transforms (General Transforms, Latin-ASCII).
#' \url{https://unicode-org.github.io/icu/userguide/transforms/general/}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' ConfigNormalizeName("Data Referência")
#' ConfigNormalizeName("ab")
#' ConfigNormalizeName(NA_character_)
#' }
#'
#' @keywords internal
ConfigNormalizeName <- function(configKey){

  ## Aceita so texto escalar nao ausente
  if(!is_string(configKey)){
    return(NA_character_)
  }

  ## Converte para snake_case sem acentos (ex.: "Data Referencia" -> "data_referencia")
  configKey <- to_snake_case(
    string           = configKey,
    transliterations = "Latin-ASCII"
  )

  ## Confere a chave convertida

  # Chave com 3 caracteres ou mais
  hasMinLength <- nchar(configKey) >= 3L

  # Chave em snake_case iniciada por letra
  isSnakeName <- grepl("^[a-z][a-z0-9]*(_[a-z0-9]+)*$", configKey)

  # Chave invalida devolve ausente
  if(!hasMinLength || !isSnakeName){
    return(NA_character_)
  }

  # Retorna a chave normalizada
  return(configKey)
}
####
## Fim
#
