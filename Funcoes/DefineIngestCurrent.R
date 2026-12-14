#' @title Definir o mês corrente da ingestão
#'
#' @usage
#' DefineIngestCurrent(zipFilesTable)
#'
#' @description
#' Define o mês de referência da `IngestCurrent` e o grava no armazenamento da
#' configuração.
#'
#' @details
#' O mês corrente é o mais antigo com ZIP na entrada, pois os ZIPs só saem da entrada
#' quando o mês é concluído. A função confere a consecutividade: o mês corrente não pode
#' pular o mês seguinte ao último já registrado na `BDQ.DI_INGEST_MANIFEST`. Sem
#' registros (primeira execução), qualquer mês é aceito.
#'
#' Grava `data_referencia` (`Date`) e `data_referencia_edit` (texto `AAAA-MM-DD`).
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(DefineIngestCurrent, code = FALSE), "DefineIngestCurrent")`
#'
#' @param zipFilesTable `tibble` dos ZIPs da entrada, montado por
#'   \code{\link{GenerateZipFilesTable}}, com `DATA_REFERENCIA`.
#'
#' @return `TRUE`, de forma invisível, quando o mês foi gravado.
#'
#' @seealso \code{\link{IngestCurrent}}, \code{\link{ConfigSet}}
#'
#' @references
#' lubridate: Make Dealing with Dates a Little Easier. \url{https://lubridate.tidyverse.org/}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' DefineIngestCurrent(zipFilesTable)
#' ConfigGet("data_referencia")
#' }
#'
#' @export
DefineIngestCurrent <- function(zipFilesTable){

  ## O mes corrente e o mais antigo ainda na entrada; os ZIPs saem so com o mes concluido
  dataReferencia <- min(zipFilesTable$DATA_REFERENCIA)

  ## Consecutividade: o mes corrente nao pode pular o mes seguinte ao ultimo carregado
  lastMonthLoaded <- Db("DI_INGEST_MANIFEST", exibirTabela = FALSE) |>
    summarise(
      DATA_REFERENCIA = max(DATA_REFERENCIA, na.rm = TRUE)
    ) |>
    pull(DATA_REFERENCIA) |>
    as_date(tz = "UTC")

  # Mes seguinte ao ultimo carregado; sem registros (primeira execucao), o proprio mes corrente
  nextMonth <- dataReferencia
  if(!is.na(lastMonthLoaded)){
    nextMonth <- lastMonthLoaded + months(1L)
  }

  # Interrompe quando o mes corrente pula o mes seguinte ao ultimo carregado
  if(dataReferencia > nextMonth){
    cli_abort("O mês {dataReferencia} da entrada pula o mês {nextMonth}, ainda não carregado.")
  }

  ## Grava a data corrente no armazenamento da configuracao

  # Data referencia
  ConfigSet(
    configKey   = "data_referencia",
    configValue = dataReferencia
  )

  # Data referencia editada
  ConfigSet(
    configKey   = "data_referencia_edit",
    configValue = as.character(dataReferencia)
  )

  # Retorna TRUE: data corrente gravada
  return(invisible(TRUE))
}
####
## Fim
#
