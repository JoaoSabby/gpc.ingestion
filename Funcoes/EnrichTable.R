#' @title Enriquecer a tabela validada com a função própria da tabela
#'
#' @usage
#' EnrichTable(validatedTable)
#'
#' @description
#' Chama, quando existe, a função \code{EnrichTable_<TABLE_NAME>} da tabela, que
#' acrescenta ou melhora colunas na própria tabela de trabalho do DuckDB, e confere que
#' a quantidade de linhas não mudou.
#'
#' @details
#' Sem função de enriquecimento definida para a tabela, a tabela validada segue sem
#' alteração. Com função, ela é chamada por \code{exec()} com a tabela validada e atua
#' diretamente sobre a tabela tipada \code{dk.INGESTION.<TABLE_NAME>_TYPE}. Depois, a
#' contagem de linhas da tabela tipada, lida por \code{\link{DbPull}}, é comparada com
#' \code{TYPE_ROW_COUNT}; a diferença interrompe a carga com \code{cli_abort()}. O nó
#' está comentado na fase Validation até a primeira tabela que precise.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(EnrichTable, code = FALSE), "EnrichTable")`
#'
#' @param validatedTable \code{tibble} de uma linha com a chave da carga,
#'   \code{TABLE_NAME} e \code{TYPE_ROW_COUNT} (\code{integer64}); é o \code{dataBatch}
#'   devolvido por \code{\link{ValidateTableBatch}}.
#'
#' @return O próprio \code{validatedTable}, sem alteração de colunas.
#'
#' @seealso \code{\link{ValidateTableBatch}}, \code{\link{CopyTableStageOracle}}
#'
#' @references
#' targets: Dynamic Function-Oriented Make-Like Declarative Pipelines.
#' \url{https://docs.ropensci.org/targets/}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' enrichedTable <- EnrichTable(validatedTable = validatedTable)
#' }
#'
#' @export
EnrichTable <- function(validatedTable){

  ## Define a tabela enriquecida: a propria tabela validada, quando nao ha enriquecimento
  LoggerPipelineBlock(
    "Define a tabela enriquecida: a propria tabela validada, quando nao ha enriquecimento"
  )

  # Nome da funcao de enriquecimento propria da tabela
  enrichFunction <- paste0("EnrichTable_", validatedTable$TABLE_NAME)

  # Tabela enriquecida; sem funcao propria, igual a validada
  enrichedTable <- validatedTable

  # Sem funcao de enriquecimento, segue com a tabela validada
  if(!exists(enrichFunction, mode = "function")){
    return(enrichedTable)
  }

  ## Acrescenta ou melhora colunas: a funcao da tabela atualiza a propria tabela de trabalho
  LoggerPipelineBlock(
    "Acrescenta ou melhora colunas: a funcao da tabela atualiza a propria tabela de trabalho"
  )
  exec(enrichFunction, validatedTable)

  ## Confere que o enriquecimento manteve as linhas
  LoggerPipelineBlock("Confere que o enriquecimento manteve as linhas")

  # Linhas da tabela depois do enriquecimento
  enrichedRowCount <- tbl(
    src = DuckdbConnection(),
    from = I(paste0("dk.INGESTION.", validatedTable$TABLE_NAME, "_TYPE"))
  ) |>
    count() |>
    DbPull("n") |>
    as.integer64()

  # Interrompe quando o enriquecimento mudou a quantidade de linhas
  if(enrichedRowCount != validatedTable$TYPE_ROW_COUNT){
    cli_abort("{.fn {enrichFunction}} mudou a quantidade de linhas.")
  }

  # Retorna a tabela enriquecida
  return(enrichedTable)
}
####
## Fim
#
