#' @title Compor a lista de tabelas da ingestão do mês
#'
#' @usage
#' ComposeIngestionTableList(zipFilesTable)
#'
#' @description
#' Lista as tabelas qualificadas no mapeamento que têm ZIP do mês corrente na entrada.
#'
#' @details
#' Lê da `BDQ.DI_INGEST_MAPPING` as tabelas com `LIFECYCLE_STAGE = "QUALIFIED"`
#' (`BATCH_NUM`, `TABLE_CODE`, `TABLE_NAME`, `LOAD_MODE`) e as junta, por `BATCH_NUM`,
#' aos ZIPs de `zipFilesTable` do mês `ConfigGet("data_referencia")`. Interrompe com
#' erro quando o mapeamento não tem tabela qualificada ou quando nenhuma delas tem ZIP
#' do mês.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(ComposeIngestionTableList, code = FALSE), "ComposeIngestionTableList")`
#'
#' @param zipFilesTable `tibble` dos ZIPs da entrada, montado por
#'   \code{\link{GenerateZipFilesTable}}, com `BATCH_NUM` e `DATA_REFERENCIA`.
#'
#' @return `tibble` com uma linha por tabela a processar: `DATA_REFERENCIA`, as colunas
#'   do mapeamento e as colunas do ZIP.
#'
#' @seealso \code{\link{IngestCurrent}}, \code{\link{GenerateZipFilesTable}}
#'
#' @references
#' Wickham, H. et al. dplyr: Two-table verbs.
#' \url{https://dplyr.tidyverse.org/articles/two-table.html}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' ingestionTableList <- ComposeIngestionTableList(zipFilesTable)
#' }
#'
#' @export
ComposeIngestionTableList <- function(zipFilesTable){

  ## Tabelas qualificadas no mapeamento
  ingestionTableList <- Db("DI_INGEST_MAPPING", exibirTabela = FALSE) |>
    filter(
      LIFECYCLE_STAGE == "QUALIFIED"
    ) |>
    select(BATCH_NUM, TABLE_CODE, TABLE_NAME, LOAD_MODE) |>
    arrange(BATCH_NUM, TABLE_CODE) |>
    collect()

  # Se a tabela de mapeamento esta em branco deve abortar
  if(nrow(ingestionTableList) == 0L){
    cli_abort("Nenhuma tabela qualificada em {.val DI_INGEST_MAPPING}.")
  }

  # Incorpora zip de importacaoo
  ingestionTableList %<>%
    inner_join(
      zipFilesTable |>
        filter(
          DATA_REFERENCIA == ConfigGet("data_referencia")
        ),
      by = "BATCH_NUM"
    ) |>
    select(DATA_REFERENCIA, everything())

  # Interrompe quando nenhuma tabela qualificada tem ZIP do mes na entrada
  if(nrow(ingestionTableList) == 0L){
    cli_abort("Nenhuma tabela qualificada com ZIP do mês {ConfigGet('data_referencia_edit')}.")
  }

  # Retorna a configuracao do pipeline com a lista de tabelas
  return(ingestionTableList)
}
####
## Fim
#
