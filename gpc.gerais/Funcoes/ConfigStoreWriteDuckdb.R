#' @title Gravar uma chave da configuração no DuckDB
#'
#' @usage
#' ConfigStoreWriteDuckdb(configKey, configValue)
#'
#' @description
#' Grava ou substitui a linha de uma chave na tabela `im.main.CT_CONFIG_STORE`, com o
#' valor na coluna da sua classe.
#'
#' @details
#' A coluna do valor é escolhida pela classe:
#'
#' | Valor | Coluna |
#' | --- | --- |
#' | vetor `numeric` sem atributos | `DOUBLE_VALUE` (`DOUBLE[]`) |
#' | vetor `integer` sem atributos | `INTEGER_VALUE` (`INTEGER[]`) |
#' | vetor `logical` sem atributos | `LOGICAL_VALUE` (`BOOLEAN[]`) |
#' | vetor `character` sem atributos | `CHARACTER_VALUE` (`VARCHAR[]`) |
#' | qualquer outro objeto | `RAW_VALUE` (`BLOB`) |
#'
#' "Qualquer outro objeto" inclui lista, data, fator, vetor com nomes e tibble. Ele é
#' gravado como `serialize(configValue, NULL)`.
#'
#' A linha é um `tibble` com `CONFIG_KEY` e a coluna escolhida, com o valor dentro de
#' uma lista. A substituição é feita em dois passos: \code{\link{ConfigStoreRemove}}
#' apaga a linha anterior e `DuckdbWriteTable()` anexa a nova, sem `truncate`. A remoção
#' passa pelo roteador, que só chega a esta função quando `R_DB_KEY_VALUE` é `duckdb`.
#'
#' ::: {.callout-warning}
#' Os dois passos não estão numa mesma transação. Se a gravação falhar depois da
#' remoção, a chave fica sem valor.
#' :::
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(ConfigStoreWriteDuckdb, code = FALSE), "ConfigStoreWriteDuckdb")`
#'
#' @param configKey Texto escalar com a chave já normalizada em snake_case.
#' @param configValue Valor a gravar, diferente de `NULL`.
#'
#' @return Retorna invisivelmente (`invisible`) `TRUE`.
#'
#' @seealso \code{\link{ConfigStoreWrite}}, \code{\link{ConfigStoreReadDuckdb}},
#'   \code{\link{ConfigStoreRemoveDuckdb}}, \code{\link[base]{serialize}}
#'
#' @references
#' DuckDB. List Type. \url{https://duckdb.org/docs/stable/sql/data_types/list}
#'
#' DuckDB. Blob Type. \url{https://duckdb.org/docs/stable/sql/data_types/blob}
#'
#' R Core Team. Serialization Interface for Single Objects (`serialize`).
#' \url{https://stat.ethz.ch/R-manual/R-devel/library/base/html/serialize.html}
#'
#' DBI. Copy data frames to database tables (`dbWriteTable`).
#' \url{https://dbi.r-dbi.org/reference/dbWriteTable.html}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' ConfigStoreWriteDuckdb(
#'   configKey   = "data_referencia",
#'   configValue = as.Date("2026-12-01")
#' )
#' }
#'
#' @keywords internal
ConfigStoreWriteDuckdb <- function(configKey, configValue){

  ## Escolhe a coluna do valor

  # Coluna de lista de cada classe primitiva
  valueColumns <- c(
    numeric   = "DOUBLE_VALUE",
    integer   = "INTEGER_VALUE",
    logical   = "LOGICAL_VALUE",
    character = "CHARACTER_VALUE"
  )

  # Vetor primitivo sem atributos vai na coluna da sua classe
  isPrimitive <- is.null(attributes(configValue)) &&
    class(configValue)[[1L]] %in% names(valueColumns)

  # Qualquer outro objeto vai serializado na coluna binaria
  valueColumn <- "RAW_VALUE"
  valueContent <- serialize(configValue, NULL)
  if(isPrimitive){
    valueColumn <- valueColumns[[class(configValue)[[1L]]]]
    valueContent <- configValue
  }

  ## Monta a linha da chave
  configRow <- tibble(
    CONFIG_KEY     = configKey,
    !!valueColumn := list(valueContent)
  )

  ## Substitui a chave: apaga a linha anterior e grava a nova
  ConfigStoreRemove(configKey)
  DuckdbWriteTable(
    table_catalog = "im",
    table_name    = "CT_CONFIG_STORE",
    table_value   = configRow
  )

  # Retorna TRUE: valor gravado
  return(invisible(TRUE))
}
####
## Fim
#
