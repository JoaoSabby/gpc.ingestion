#' @title Gravar uma lista de chaves de configuração
#'
#' @usage
#' ConfigLoad(configList)
#'
#' @description
#' Grava cada nó do primeiro nível de `configList` como uma chave do armazenamento
#' chave-valor da configuração, com o nome do nó como chave.
#'
#' @details
#' Antes de gravar qualquer nó, a função confere os nomes com `names2()`: se algum nó
#' não tiver nome ou tiver nome em branco, nada é gravado e a função interrompe com
#' `cli_abort()`.
#'
#' Cada nó é gravado por \code{\link{ConfigSet}}, com as mesmas regras de normalização e
#' de valor `NULL`. Nós aninhados não viram chaves próprias: o valor de um nó que é lista
#' é gravado inteiro, serializado. Chaves que já existem são substituídas; as demais
#' chaves gravadas ficam como estão.
#'
#' ::: {.callout-note}
#' A gravação não é atômica: se a gravação de um nó falhar, os nós anteriores já estão
#' gravados.
#' :::
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(ConfigLoad, code = FALSE), "ConfigLoad")`
#'
#' @param configList Lista nomeada, como a lida de um YAML. Cada nó do primeiro nível
#'   precisa de nome não vazio.
#'
#' @return Retorna invisivelmente (`invisible`) `TRUE`.
#'
#' @seealso \code{\link{ConfigSet}}, \code{\link{ConfigList}},
#'   \code{\link{ConfigReset}}, \code{\link[purrr]{walk2}}, \code{\link[rlang]{names2}}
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
#' ConfigLoad(list(meses_perfil = 12L, paleta = c("#1b9e77", "#d95f02")))
#' }
#'
#' @export
ConfigLoad <- function(configList){

  ## Chave em branco interrompe antes de gravar qualquer no
  if(any(str_trim(names2(configList)) == "")){
    cli_abort("A lista tem nó sem chave ou com chave em branco.", call = caller_env())
  }

  ## Grava cada no do primeiro nivel da lista como uma chave, pelo ConfigSet
  walk2(
    .x = names(configList),
    .y = configList,
    .f = ConfigSet
  )

  # Retorna TRUE: lista gravada
  return(invisible(TRUE))
}
####
## Fim
#
