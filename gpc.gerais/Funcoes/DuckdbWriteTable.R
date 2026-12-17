#' @title Gravar um tibble numa tabela existente do DuckDB
#'
#' @usage
#' DuckdbWriteTable(tableCatalog, tableName, tableValue, truncate = FALSE, logger = TRUE)
#'
#' @description
#' Acrescenta os registros de `tableValue` numa tabela que já existe no DuckDB e devolve
#' o número de registros gravados. Com `truncate = TRUE`, esvazia a tabela antes.
#'
#' @details
#' A tabela de destino é identificada por `Id()` do DBI, com o catálogo `tableCatalog`, o
#' esquema `main` e a tabela `tableName`. O nome qualificado é protegido por
#' `dbQuoteIdentifier()`, o que evita injeção pelo nome da tabela.
#'
#' | `truncate` | Efeito |
#' | --- | --- |
#' | `FALSE` (padrão) | acumula: os registros são acrescentados aos existentes |
#' | `TRUE` | começa do zero: `TRUNCATE` e depois a gravação |
#'
#' A gravação usa `dbWriteTable()` com `overwrite = FALSE` e `append = TRUE`, que no
#' pacote `duckdb` executa `dbAppendTable()`: um `INSERT INTO` com as colunas de
#' `tableValue`, casadas pelo nome. Colunas da tabela ausentes no tibble recebem o valor
#' padrão; coluna do tibble que não existe na tabela gera erro. A estrutura, os tipos e as
#' constraints vêm do DDL, executado à parte.
#'
#' ::: {.callout-warning}
#' A tabela deve existir. Se não existir, o `dbWriteTable()` do pacote `duckdb` a cria a
#' partir do tibble (`CREATE TABLE ... AS SELECT`), sem as constraints do DDL.
#' :::
#'
#' ::: {.callout-note}
#' Todas as operações usam a conexão de \code{\link{DuckdbConnection}}, chamada a cada
#' passo, sem guardar a conexão em variável.
#' :::
#'
#' O erro do DuckDB na gravação é capturado por \code{try_fetch()} e relançado por
#' \code{cli_abort()} com a tabela, o número de registros e as colunas do tibble, tendo o
#' erro original como causa (\code{parent}).
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(DuckdbWriteTable, code = FALSE), "DuckdbWriteTable")`
#'
#' @param tableCatalog Texto escalar com o catálogo anexado à conexão: `"dk"`, `"im"` ou
#'   `"local"`.
#' @param tableName Texto escalar com o nome da tabela de destino no esquema `main`.
#' @param tableValue `tibble` com os registros a gravar, com colunas de mesmo nome que as
#'   da tabela.
#' @param truncate Lógico escalar. `TRUE` esvazia a tabela antes da gravação; `FALSE`
#'   (padrão) acrescenta aos registros existentes.
#'
#' @param logger Lógico escalar. `TRUE` (padrão) registra o SQL e as linhas no log do
#'   pipeline, somente dentro de um pipeline `targets` em execução; `FALSE` não registra.
#'
#' @return `integer64` com o número de registros gravados, igual a `nrow(tableValue)`.
#'
#' @seealso \code{\link{DuckdbConnection}}, \code{\link{DuckdbExecuteTemplate}},
#'   \code{\link[DBI]{Id}}, \code{\link[DBI]{dbWriteTable}},
#'   \code{\link[DBI]{dbQuoteIdentifier}}
#'
#' @references
#' DBI. Copy data frames to database tables (`dbWriteTable`).
#' \url{https://dbi.r-dbi.org/reference/dbWriteTable.html}
#'
#' DBI. Refer to a table nested in a hierarchy (`Id`).
#' \url{https://dbi.r-dbi.org/reference/Id.html}
#'
#' DuckDB. TRUNCATE Statement. \url{https://duckdb.org/docs/stable/sql/statements/delete}
#'
#' DuckDB. R Client. \url{https://duckdb.org/docs/stable/clients/r}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' DuckdbWriteTable(
#'   tableCatalog = "im",
#'   tableName    = "CT_CONFIG_STORE",
#'   tableValue   = tibble(CONFIG_KEY = "meses_perfil", INTEGER_VALUE = list(12L))
#' )
#' }
#'
#' @export
DuckdbWriteTable <- function(tableCatalog, tableName, tableValue, truncate = FALSE, logger = TRUE){

  ## Identifica a tabela de destino
  tableId <- Id(
    catalog = tableCatalog,
    schema = "main",
    table = tableName
  )

  ## Esvazia a tabela quando pedido, mantendo estrutura e restricoes

  # Nome qualificado e protegido da tabela
  tableQuoted <- dbQuoteIdentifier(
    conn = DuckdbConnection(),
    x = tableId
  )

  # Remove os registros sem recriar a tabela
  if(truncate){
    dbExecute(
      conn = DuckdbConnection(),
      statement = glue("TRUNCATE {tableQuoted}")
    )
  }

  ## Acrescenta os registros na tabela existente; o erro do banco volta com a tabela e o volume
  try_fetch(
    expr = dbWriteTable(
      conn = DuckdbConnection(),
      name = tableId,
      value = tableValue,
      overwrite = FALSE,
      append = TRUE
    ),
    error = function(duckdbError){

      # Registros e colunas do tibble para a mensagem
      tableRows <- nrow(tableValue)
      tableColumns <- names(tableValue)

      # Interrompe com a tabela e o volume, tendo o erro do banco como causa
      cli_abort(
        paste0(
          "Falha ao gravar os registros no DuckDB na tabela {tableCatalog}.main.{tableName}; ",
          "registros: {tableRows}; colunas: {.val {tableColumns}}"
        ),
        parent = duckdbError
      )
    }
  )

  # Numero de registros gravados
  writtenRows <- as.integer64(nrow(tableValue))

  ## Registra a gravacao no log do pipeline
  if(logger){
    LoggerPipelineQuery(
      TABLE_NAME = paste(tableCatalog, "main", tableName, sep = "."),
      TRUNCATE = truncate,
      ROWS = writtenRows
    )
  }

  # Retorna o numero de registros gravados
  return(writtenRows)
}
####
## Fim
#
