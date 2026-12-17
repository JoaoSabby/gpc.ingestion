#' @title Ler a configuração gravada no DuckDB
#'
#' @usage
#' ConfigStoreReadDuckdb()
#'
#' @description
#' Lê todas as linhas da tabela `im.main.CT_CONFIG_STORE` e devolve o valor de cada
#' chave com a classe original, numa lista nomeada pela chave.
#'
#' @details
#' A tabela tem uma linha por chave, com o valor em uma única coluna preenchida:
#'
#' | Coluna | Tipo DuckDB | Conteúdo |
#' | --- | --- | --- |
#' | `CONFIG_KEY` | `VARCHAR` | chave em snake_case |
#' | `DOUBLE_VALUE` | `DOUBLE[]` | vetor `numeric` |
#' | `INTEGER_VALUE` | `INTEGER[]` | vetor `integer` |
#' | `LOGICAL_VALUE` | `BOOLEAN[]` | vetor `logical` |
#' | `CHARACTER_VALUE` | `VARCHAR[]` | vetor `character` |
#' | `RAW_VALUE` | `BLOB` | objeto serializado por `serialize()` |
#'
#' As linhas são lidas com `dplyr` sobre a conexão de \code{\link{DuckdbConnection}} e
#' trazidas ao R por `collect()`. Para cada linha, `pmap()` recebe as colunas de valor:
#' se `RAW_VALUE` está preenchida, o objeto volta por `unserialize()`; senão, o valor é a
#' única coluna de lista não nula, obtida com `discard(is.null)` e `pluck()`. Um vetor
#' vazio gravado (ex.: `character(0)`) volta vazio, e não `NULL`.
#'
#' O erro do DuckDB na leitura é capturado por \code{try_fetch()} e relançado por
#' \code{cli_abort()} com a tabela, tendo o erro original como causa (\code{parent}).
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(ConfigStoreReadDuckdb, code = FALSE), "ConfigStoreReadDuckdb")`
#'
#' @return Lista nomeada por `CONFIG_KEY`, com o valor de cada chave. Tabela vazia
#'   devolve lista vazia.
#'
#' @seealso \code{\link{ConfigStoreRead}}, \code{\link{ConfigStoreWriteDuckdb}},
#'   \code{\link{DuckdbConnection}}, \code{\link[base]{unserialize}},
#'   \code{\link[purrr]{pmap}}, \code{\link[purrr]{discard}}
#'
#' @references
#' DuckDB. List Type. \url{https://duckdb.org/docs/stable/sql/data_types/list}
#'
#' DuckDB. Blob Type. \url{https://duckdb.org/docs/stable/sql/data_types/blob}
#'
#' R Core Team. Serialization Interface for Single Objects (`serialize`).
#' \url{https://stat.ethz.ch/R-manual/R-devel/library/base/html/serialize.html}
#'
#' dbplyr: A dplyr back end for databases. \url{https://dbplyr.tidyverse.org/}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' ConfigStoreReadDuckdb()
#' }
#'
#' @keywords internal
ConfigStoreReadDuckdb <- function(){

  ## Le todas as linhas do armazenamento; o erro do banco volta com a tabela
  configRows <- try_fetch(
    expr = tbl(
      src = DuckdbConnection(),
      from = I("im.main.CT_CONFIG_STORE")
    ) |>
      collect(),
    error = function(duckdbError){
      cli_abort(
        "Falha ao ler a configuração no DuckDB, tabela im.main.CT_CONFIG_STORE.",
        parent = duckdbError
      )
    }
  )

  ## Converte cada linha no valor gravado
  configValues <- pmap(
    .l = select(
      .data = configRows,
      -CONFIG_KEY
    ),
    .f = \(...){

      # Colunas da linha; as nao preenchidas chegam NULL
      configRow <- list(...)

      # Objeto com atributos ou estrutura, gravado serializado
      if(!is.null(configRow$RAW_VALUE)){
        configValue <- unserialize(configRow$RAW_VALUE)
        return(configValue)
      }

      # Vetor primitivo da unica coluna de lista nao nula; vetor vazio tambem e valor
      configValue <- pluck(
        .x = discard(
          .x = configRow,
          .p = is.null
        ),
        1L
      )

      # Retorna o valor da linha
      return(configValue)
    }
  )

  ## Nomeia cada valor pela chave
  configList <- set_names(
    x = configValues,
    nm = configRows$CONFIG_KEY
  )

  # Retorna a lista de valores nomeada pela chave
  return(configList)
}
####
## Fim
#
