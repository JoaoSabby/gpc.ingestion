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
#' uma lista. A substituição é feita em dois passos, dentro de uma única transação
#' aberta por `dbWithTransaction()` na conexão de \code{\link{DuckdbConnection}}:
#' \code{\link{ConfigStoreRemoveDuckdb}} apaga a linha anterior e `DuckdbWriteTable()`
#' anexa a nova, sem `truncate`. Se a gravação falhar, a transação é desfeita e a chave
#' mantém o valor anterior.
#'
#' ::: {.callout-note}
#' A transação supõe que `DuckdbExecuteTemplate()` e `DuckdbWriteTable()` usam a mesma
#' conexão de \code{\link{DuckdbConnection}} e não abrem transação própria.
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
#'   \code{\link{ConfigStoreRemoveDuckdb}}, \code{\link[DBI]{dbWithTransaction}},
#'   \code{\link[base]{serialize}}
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
#' DBI. Self-contained SQL transactions (`dbWithTransaction`).
#' \url{https://dbi.r-dbi.org/reference/dbWithTransaction.html}
#'
#' DuckDB. Transaction Management.
#' \url{https://duckdb.org/docs/stable/sql/statements/transactions}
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

  # Conteudo serializado do objeto
  valueContent <- serialize(configValue, NULL)

  # Tipo primitivo vai na coluna do seu tipo
  if(isPrimitive){
    valueColumn <- valueColumns[[class(configValue)[[1L]]]]
    valueContent <- configValue
  }

  ## Monta a linha da chave
  configRow <- tibble(
    CONFIG_KEY     = configKey,
    !!valueColumn := list(valueContent)
  )

  ## Substitui a chave numa transacao: falha na gravacao desfaz a remocao
  dbWithTransaction(
    conn = DuckdbConnection(),
    code = {

      # Apaga a linha anterior da chave
      ConfigStoreRemoveDuckdb(configKey)

      # Grava a nova linha da chave
      DuckdbWriteTable(
        tableCatalog = "im",
        tableName    = "CT_CONFIG_STORE",
        tableValue   = configRow
      )
    }
  )

  # Retorna TRUE: valor gravado
  return(invisible(TRUE))
}
####
## Fim
#
