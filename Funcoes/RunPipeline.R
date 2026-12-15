#' @title Executar o pipeline de uma tabela no mês
#'
#' @usage
#' RunPipeline(ingestionTable)
#'
#' @description
#' Executa o pipeline \code{targets} de uma tabela em um mês, no store próprio da
#' tabela e mês, e devolve o resultado lido no Oracle; a tabela que já tem manifesto
#' concluído no mês é pulada.
#'
#' @details
#' A tabela já carregada, segundo \code{\link{IsIngestionTableLoaded}}, devolve
#' \code{SKIPPED} sem processar. Caso contrário, a tabela é gravada em
#' \code{ConfigSet("ingestion_table")}, lida pelos nós em outros processos;
#' \code{pipeline_concluded} recebe \code{FALSE}; o store
#' anterior é apagado por \code{tar_destroy()}, pois toda execução começa do zero; a
#' pasta \code{logger} do store é criada; e o \code{tar_make()} roda com \code{use_crew
#' = TRUE} e o script de caminho completo. O erro de um nó vira falha da tabela, com a
#' mensagem no resultado, e as demais tabelas seguem.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(RunPipeline, code = FALSE), "RunPipeline")`
#'
#' @param ingestionTable \code{tibble} de uma linha da lista de tabelas, com
#'   \code{TABLE_CODE}, \code{DATA_REFERENCIA} e \code{STORE_PIPELINE}.
#'
#' @return \code{tibble} de uma linha com \code{TABLE_CODE}, \code{DATA_REFERENCIA},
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

  ## Encerra sem processar a tabela que ja tem manifesto no mes

  # Se ja processou a tabela
  if(IsIngestionTableLoaded(ingestionTable)){

    # Carrega informacoes para marcar o skip
    skippedResult <- tibble(
      TABLE_CODE       = ingestionTable$TABLE_CODE,
      DATA_REFERENCIA  = as.character(ingestionTable$DATA_REFERENCIA),
      LOAD_STATUS      = "SKIPPED",
      LOADED_ROW_COUNT = NA_integer64_,
      MESSAGE          = "Mês já carregado"
    )

    # Retorna que para a tabela o processo ja estava pronto
    return(skippedResult)
  }

  ## Grava a tabela a processar, lida pelos nos do pipeline em outros processos
  ConfigSet(
    configKey   = "ingestion_table",
    configValue = ingestionTable
  )

  ## Marca o pipeline como nao concluido; o no do manifesto marca a conclusao quando o arquivo
  ## e igual ao da ultima entrega
  ConfigSet(
    configKey = "pipeline_concluded",
    configValue = FALSE
  )

  ## Apaga o store anterior da tabela no mes, pois toda execucao comeca do zero
  tar_destroy(
    destroy = "all",
    ask     = FALSE,
    store   = ingestionTable$STORE_PIPELINE
  )

  ## Cria a pasta do log do pipeline no store, antes de os nos gravarem nela
  dir.create(
    path      = file.path(ingestionTable$STORE_PIPELINE, "logger"),
    recursive = TRUE
  )

  ## Executa o pipeline no store da tabela e mes

  # O erro de um no vira falha da tabela, com a mensagem no resultado, e as demais
  # tabelas seguem; sem erro, a mensagem fica NULL
  pipelineResult <- tryCatch(
    expr = tar_make(
      script   = "/soft/bdq/link/ufrgs/gpc.ingestion/_targets.R",
      store    = ingestionTable$STORE_PIPELINE,
      reporter = "balanced",
      use_crew = TRUE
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
