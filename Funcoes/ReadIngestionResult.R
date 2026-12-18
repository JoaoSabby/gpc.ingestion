#' @title Ler o resultado da ingestão de uma tabela no mês
#'
#' @usage
#' ReadIngestionResult(ingestionTable, pipelineResult = NULL)
#'
#' @description
#' Lê no Oracle o manifesto da tabela no mês, atualizado pela execução corrente, e
#' combina sua fase com o resultado do pipeline, devolvendo a situação da tabela
#' (\code{COMPLETE} ou \code{FAIL}), as linhas carregadas e a mensagem.
#'
#' @details
#' O manifesto é único por \code{(DATA_REFERENCIA, TABLE_NAME)} e é lido com o
#' \code{ID_DI_INGEST_RUN} da execução corrente, que o pipeline grava a cada fase.
#'
#' A tabela é concluída quando o pipeline não teve erro e o manifesto está em fase final:
#' \code{CONCLUDED} (carga) ou \code{REGISTERED} (mês já no Oracle, só DI e DQ). Também é
#' concluída quando o arquivo é igual ao da última entrega do MERGE
#' (\code{pipeline_concluded} verdadeiro e manifesto \code{CONCLUDED}): nesse caso os nós
#' seguintes à extração são dispensados pela \code{\link{HookOuterOperation}}. Nos
#' demais casos prevalece o erro do pipeline, pois ele pode ter ocorrido depois da
#' conclusão, na limpeza; sem erro registrado, a mensagem indica a falta de manifesto
#' final.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(ReadIngestionResult, code = FALSE), "ReadIngestionResult")`
#'
#' @param ingestionTable \code{tibble} de uma linha da lista de tabelas, com
#'   \code{TABLE_NAME} e \code{DATA_REFERENCIA}.
#' @param pipelineResult Mensagem do erro do \code{tar_make()}, ou \code{NULL} (padrão)
#'   quando o pipeline terminou sem erro.
#'
#' @return \code{tibble} de uma linha com \code{TABLE_NAME}, \code{DATA_REFERENCIA},
#'   \code{LOAD_STATUS}, \code{LOADED_ROW_COUNT} (\code{integer64}) e \code{MESSAGE}.
#'
#' @seealso \code{\link{RunPipeline}}, \code{\link{IngestCurrent}}
#'
#' @references
#' dbplyr: A dplyr back end for databases. \url{https://dbplyr.tidyverse.org/}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' ingestionResult <- ReadIngestionResult(
#'   ingestionTable = ingestionTable,
#'   pipelineResult = NULL
#' )
#' }
#'
#' @export
ReadIngestionResult <- function(ingestionTable, pipelineResult = NULL){

  ## Le o manifesto da tabela no mes atualizado nesta execucao
  runManifest <- Db("DI_INGEST_MANIFEST", exibirTabela = FALSE) |>
    filter(
      DATA_REFERENCIA == !!ingestionTable$DATA_REFERENCIA,
      TABLE_NAME == !!ingestionTable$TABLE_NAME,
      ID_DI_INGEST_RUN == !!ConfigGet("ingest_run_id")
    ) |>
    select(INGEST_PHASE, LOADED_ROW_COUNT) |>
    DbCollect()

  # Manifesto em fase final: carga concluida ou mes ja no Oracle registrado
  isFinal <- isTRUE(runManifest$INGEST_PHASE %in% c("CONCLUDED", "REGISTERED"))

  # Pipeline sem erro
  isPipelineOk <- is.null(pipelineResult)

  # Arquivo igual ao da ultima entrega: a extracao concluiu o manifesto e os nos seguintes
  # foram dispensados pela HookOuterOperation
  isSameFile <- isFinal && isTRUE(ConfigGet("pipeline_concluded"))

  # Tabela concluida: pipeline sem erro e manifesto final, ou arquivo igual; nos demais
  # casos o erro do pipeline prevalece, pois pode ter ocorrido depois da conclusao, na limpeza
  isComplete <- (isPipelineOk && isFinal) || isSameFile

  ## Monta o resultado da tabela

  # Mensagem da falha: o erro do pipeline ou, sem ele, a falta de manifesto final
  failMessage <- "Entrega sem manifesto final; erro no relatório do targets"

  # Usa o erro do pipeline quando houver
  if(!is.null(pipelineResult)){
    failMessage <- pipelineResult
  }

  # Resultado padrao: falha
  ingestionResult <- tibble(
    TABLE_NAME = ingestionTable$TABLE_NAME,
    DATA_REFERENCIA = as.character(ingestionTable$DATA_REFERENCIA),
    LOAD_STATUS = "FAIL",
    LOADED_ROW_COUNT = NA_integer64_,
    MESSAGE = failMessage
  )

  # Tabela concluida com as linhas carregadas
  if(isComplete){
    ingestionResult$LOAD_STATUS <- "COMPLETE"
    ingestionResult$LOADED_ROW_COUNT <- as.integer64(runManifest$LOADED_ROW_COUNT)
    ingestionResult$MESSAGE <- runManifest$INGEST_PHASE
  }

  # Mensagem do arquivo igual ao da ultima entrega
  if(isSameFile){
    ingestionResult$MESSAGE <- "Arquivo igual ao da última entrega"
  }

  # Retorna o resultado da tabela no mes
  return(ingestionResult)
}
####
## Fim
#
