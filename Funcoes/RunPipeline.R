#' @title Executar o pipeline de uma tabela no mês
#'
#' @usage
#' RunPipeline(ingestionTable)
#'
#' @description
#' Executa o pipeline \code{targets} de uma tabela em um mês, no store próprio da
#' tabela e mês, e devolve o resultado lido no Oracle.
#'
#' @details
#' A tabela que já tem manifesto final no mês (\code{CONCLUDED} ou \code{REGISTERED})
#' não chega a esta função: ela é
#' retirada da lista em \code{\link{IngestCurrent}}. O store anterior é apagado por
#' \code{tar_destroy()}, pois toda execução começa do zero; a pasta \code{logger} do
#' store é criada por \code{\link{DirCreate}}, que interrompe quando não consegue;
#' \code{pipeline_concluded} recebe \code{FALSE}, \code{pipeline_skipped_steps} recebe \code{""}; a tabela é
#' gravada em \code{ConfigSet("pipeline_ingestion_table")}, lida pelos nós em outros processos; e o
#' \code{tar_make()} roda com \code{use_crew = TRUE}, o script de caminho completo e a
#' saída da sessão principal (reporter e erro final) gravada em
#' \code{<store>/logger/tar_make.log}, pelo \code{callr_arguments}. O erro de um nó vira
#' falha da tabela, com a mensagem no resultado, e as demais tabelas seguem.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(RunPipeline, code = FALSE), "RunPipeline")`
#'
#' @param ingestionTable \code{tibble} de uma linha da lista de tabelas, com
#'   \code{TABLE_CODE}, \code{TABLE_NAME}, \code{DATA_REFERENCIA} e
#'   \code{STORE_PIPELINE}.
#'
#' @return \code{tibble} de uma linha com \code{TABLE_NAME}, \code{DATA_REFERENCIA},
#'   \code{LOAD_STATUS}, \code{LOADED_ROW_COUNT} e \code{MESSAGE}.
#'
#' @seealso \code{\link{IngestCurrent}}, \code{\link{ReadIngestionResult}},
#'   \code{\link{BuildPipeline}}
#'
#' @references
#' Landau, W. M. (2021). The targets R package. Journal of Open Source Software, 6(57),
#' 2959. \url{https://doi.org/10.21105/joss.02959}
#'
#' crew: A Distributed Worker Launcher Framework. \url{https://wlandau.github.io/crew/}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' ingestionResult <- RunPipeline(ingestionTable = ingestionTable)
#' }
#'
#' @export
RunPipeline <- function(ingestionTable){

  ## Apaga o store anterior da tabela no mes, pois toda execucao comeca do zero
  tar_destroy(
    destroy = "all",
    ask = FALSE,
    store = ingestionTable$STORE_PIPELINE
  )

  # Criacao dos stores e subpasta logger
  DirCreate(file.path(ingestionTable$STORE_PIPELINE, "logger"))

  ## Marca o pipeline como nao concluido; a extracao marca a conclusao quando o arquivo e igual ao da ultima entrega
  ConfigSet(
    configKey = "pipeline_concluded",
    configValue = FALSE
  )

  ## Limpa os nos dispensados; a conferencia da particao os marca quando o mes ja foi carregado
  ConfigSet(
    configKey = "pipeline_skipped_steps",
    configValue = ""
  )

  ## Grava a tabela a processar, lida pelos nos do pipeline em outros processos
  ConfigSet(
    configKey = "pipeline_ingestion_table",
    configValue = ingestionTable
  )

  ## Executa o pipeline no store da tabela e mes

  # O erro de um no vira falha da tabela, com a mensagem no resultado, e as demais
  # tabelas seguem; sem erro, a mensagem fica NULL
  pipelineResult <- tryCatch(
    expr = tar_make(
      script = "/soft/bdq/link/ufrgs/gpc.ingestion/_targets.R",
      store = ingestionTable$STORE_PIPELINE,
      reporter = "balanced",
      use_crew = TRUE,
      callr_arguments = list(
        spinner = FALSE,
        stdout = file.path(ingestionTable$STORE_PIPELINE, "logger", "tar_make.log"),
        stderr = "2>&1"
      )
    ),
    error = function(pipelineError) conditionMessage(pipelineError)
  )

  ## Le o resultado da tabela no Oracle
  ingestionResult <- ReadIngestionResult(
    ingestionTable = ingestionTable,
    pipelineResult = pipelineResult
  )

  # Retorna o resultado da tabela no mes
  return(ingestionResult)
}
####
## Fim
#
