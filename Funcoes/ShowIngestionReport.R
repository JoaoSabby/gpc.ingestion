#' @title Exibir o relatório da ingestão no console
#'
#' @usage
#' ShowIngestionReport(ingestionResults)
#'
#' @description
#' Exibe uma linha por tabela e mês com a situação, as linhas carregadas e a mensagem,
#' marcada pelo alerta do \code{cli} correspondente à situação, e interrompe quando
#' alguma tabela falhou.
#'
#' @details
#' As linhas carregadas são escritas no formato brasileiro por
#' \code{\link{FormatDashboardNumber}}. As situações \code{COMPLETE}, \code{SKIPPED} e
#' \code{FAIL} usam alertas distintos. Havendo falha, a função termina com
#' \code{cli_abort()}; sem falha, informa a conclusão.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(ShowIngestionReport, code = FALSE), "ShowIngestionReport")`
#'
#' @param ingestionResults \code{tibble} com o resultado de cada tabela, como o
#'   devolvido por \code{\link{IngestCurrent}}.
#'
#' @return \code{invisible(ingestionResults)}, sem alteração.
#'
#' @seealso \code{\link{IngestCurrent}}, \code{\link{ReadIngestionResult}}
#'
#' @references
#' cli: Helpers for Developing Command Line Interfaces. \url{https://cli.r-lib.org/}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' ShowIngestionReport(ingestionResults = ingestionResults)
#' }
#'
#' @export
ShowIngestionReport <- function(ingestionResults){

  ## Monta uma linha por tabela e mes

  # Linhas carregadas no formato brasileiro; vazio quando nao houve carga
  loadedRows <- paste(FormatDashboardNumber(ingestionResults$LOADED_ROW_COUNT), "linhas")
  loadedRows[is.na(ingestionResults$LOADED_ROW_COUNT)] <- ""

  # Tabela, mes, situacao, linhas e mensagem
  reportLines <- paste(
    ingestionResults$TABLE_CODE,
    ingestionResults$DATA_REFERENCIA,
    ingestionResults$LOAD_STATUS,
    loadedRows,
    ingestionResults$MESSAGE
  )

  ## Exibe as linhas com o marcador da situacao

  # Marcador de cada situacao
  statusAlerts <- list(
    COMPLETE = cli_alert_success,
    SKIPPED  = cli_alert_info,
    FAIL     = cli_alert_danger
  )

  # Uma mensagem por linha; o texto entra como valor e nao e interpretado pelo cli
  walk2(
    .x = reportLines,
    .y = ingestionResults$LOAD_STATUS,
    .f = function(reportLine, loadStatus) statusAlerts[[loadStatus]]("{reportLine}")
  )

  ## Conta as falhas

  # Quantidade de tabelas processadas
  tableCount <- nrow(ingestionResults)

  # Quantidade de tabelas com falha
  failCount <- sum(ingestionResults$LOAD_STATUS == "FAIL")

  # Falha em qualquer tabela encerra a task com erro
  if(failCount > 0L){
    cli_abort(
      "Ingestão com {failCount} falha{?s} em {tableCount} tabela{?s}.",
      call = caller_env()
    )
  }

  ## Informa a conclusao
  cli_inform("Ingestão concluída: {tableCount} tabela{?s}.")

  # Retorna os resultados exibidos
  return(invisible(ingestionResults))
}
####
## Fim
#
