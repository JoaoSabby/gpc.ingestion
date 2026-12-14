#' @title Ler o resultado da ingestão de uma tabela no mês
#'
#' @usage
#' ReadIngestionResult(ingestionTable, pipelineResult = NULL)
#'
#' @description
#' Lê no Oracle o manifesto gravado pela execução corrente para a tabela e combina sua
#' fase com o resultado do pipeline, devolvendo a situação da tabela (\code{COMPLETE}
#' ou \code{FAIL}), as linhas carregadas e a mensagem.
#'
#' @details
#' A tabela é concluída quando o pipeline não teve erro e o manifesto está em
#' \code{CONCLUDED}, ou quando o arquivo é igual ao da última entrega (manifesto
#' concluído com \code{ID_DI_INGEST_MANIFEST_ORIGINAL}): nesse caso o nó do manifesto é
#' cancelado e os nós seguintes falham sem carregar a dependência. Nos demais casos
#' prevalece o erro do pipeline, pois ele pode ter ocorrido depois da conclusão, na
#' limpeza; sem erro registrado, a mensagem indica a falta de manifesto concluído.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(ReadIngestionResult, code = FALSE), "ReadIngestionResult")`
#'
#' @param ingestionTable \code{tibble} de uma linha da lista de tabelas, com
#'   \code{TABLE_CODE} e \code{DATA_REFERENCIA}.
#' @param pipelineResult Mensagem do erro do \code{tar_make()}, ou \code{NULL} (padrão)
#'   quando o pipeline terminou sem erro.
#'
#' @return \code{tibble} de uma linha com \code{TABLE_CODE}, \code{DATA_REFERENCIA},
#'   \code{LOAD_STATUS}, \code{LOADED_ROW_COUNT} (\code{integer64}) e \code{MESSAGE}.
#'
#' @seealso \code{\link{RunPipeline}}, \code{\link{ShowIngestionReport}}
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

  ## Le o manifesto da tabela no mes gravado nesta execucao
  runManifest <- Db("DI_INGEST_MANIFEST", exibirTabela = FALSE) |>
    filter(
      ID_DI_INGEST_RUN == !!ConfigGet("ingest_run_id"),
      TABLE_CODE == !!ingestionTable$TABLE_CODE
    ) |>
    select(INGEST_PHASE, LOADED_ROW_COUNT, ID_DI_INGEST_MANIFEST_ORIGINAL) |>
    collect()

  # Entrega concluida nesta execucao
  isConcluded <- identical(runManifest$INGEST_PHASE, "CONCLUDED")

  # Pipeline sem erro
  isPipelineOk <- is.null(pipelineResult)

  # Arquivo igual ao da ultima entrega: manifesto concluido sem carga, com a entrega de origem;
  # o no do manifesto e cancelado e os nos seguintes falham sem carregar a dependencia
  isSameFile <- isConcluded && !is.na(runManifest$ID_DI_INGEST_MANIFEST_ORIGINAL)

  # Tabela concluida: pipeline sem erro e manifesto concluido, ou arquivo igual; nos demais
  # casos o erro do pipeline prevalece, pois pode ter ocorrido depois da conclusao, na limpeza
  isComplete <- (isPipelineOk && isConcluded) || isSameFile

  ## Monta o resultado da tabela

  # Mensagem da falha: o erro do pipeline ou, sem ele, a falta de conclusao do manifesto
  failMessage <- "Entrega sem manifesto concluído; erro no relatório do targets"

  # Usa o erro do pipeline quando houver
  if(!is.null(pipelineResult)){
    failMessage <- pipelineResult
  }

  # Resultado padrao: falha
  ingestionResult <- tibble(
    TABLE_CODE = ingestionTable$TABLE_CODE,
    DATA_REFERENCIA = as.character(ingestionTable$DATA_REFERENCIA),
    LOAD_STATUS = "FAIL",
    LOADED_ROW_COUNT = NA_integer64_,
    MESSAGE = failMessage
  )

  # Tabela concluida com as linhas carregadas
  if(isComplete){
    ingestionResult$LOAD_STATUS <- "COMPLETE"
    ingestionResult$LOADED_ROW_COUNT <- as.integer64(runManifest$LOADED_ROW_COUNT)
    ingestionResult$MESSAGE <- ""
  }

  # Mensagem com a entrega de origem do arquivo
  if(isSameFile){
    ingestionResult$MESSAGE <- paste0(
      "Arquivo igual ao da entrega ",
      runManifest$ID_DI_INGEST_MANIFEST_ORIGINAL
    )
  }

  # Retorna o resultado da tabela no mes
  return(ingestionResult)
}
####
## Fim
#
