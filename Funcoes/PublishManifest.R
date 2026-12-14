#' @title Concluir o manifesto da entrega
#'
#' @usage
#' PublishManifest(tableStats, profileColumn)
#'
#' @description
#' Grava a fase \code{CONCLUDED} no manifesto da entrega, depois da carga selada, das
#' estatísticas coletadas e do perfil gravado, e confere a conclusão.
#'
#' @details
#' A atualização usa o template \code{oracle_update_DI_INGEST_MANIFEST_CONCLUDED.sql}.
#' A fase gravada é lida de volta em \code{DI_INGEST_MANIFEST}; fase diferente de
#' \code{CONCLUDED} interrompe a carga. Só a entrega concluída impede a reimportação do
#' mesmo arquivo pela \code{\link{IsIngestionTableLoaded}}.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(PublishManifest, code = FALSE), "PublishManifest")`
#'
#' @param tableStats \code{tibble} devolvido por \code{\link{GatherTableStatsOracle}};
#'   entra como dependência do nó.
#' @param profileColumn \code{tibble} devolvido por \code{\link{PublishProfile}}, com a
#'   chave da carga e o manifesto.
#'
#' @return \code{tibble} de uma linha com \code{TABLE_CODE}, \code{DATA_REFERENCIA},
#'   \code{TABLE_NAME}, \code{ID_DI_INGEST_RUN} e \code{ID_DI_INGEST_MANIFEST}.
#'
#' @seealso \code{\link{CreateManifest}}, \code{\link{PublishProfile}},
#'   \code{\link{GatherTableStatsOracle}}
#'
#' @references
#' Moreau, L.; Missier, P. (Eds.) (2013). PROV-DM: The PROV Data Model. W3C
#' Recommendation. \url{https://www.w3.org/TR/prov-dm/}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' concludedManifest <- PublishManifest(
#'   tableStats = tableStats,
#'   profileColumn = profileColumn
#' )
#' }
#'
#' @export
PublishManifest <- function(tableStats, profileColumn){

  ## Conclui a entrega: a carga foi selada, tem estatisticas e perfil gravado
  LoggerPipelineBlock("Conclui a entrega: a carga foi selada, tem estatisticas e perfil gravado")
  DuckdbOracleExecuteTemplate(
    fileTemplate = "oracle_update_DI_INGEST_MANIFEST_CONCLUDED.sql",
    tagsTemplate = list(
      tag_ingest_run_id = profileColumn$ID_DI_INGEST_RUN,
      tag_manifest_id = profileColumn$ID_DI_INGEST_MANIFEST
    )
  )

  ## Confere a conclusao gravada
  LoggerPipelineBlock("Confere a conclusao gravada")

  # Fase gravada no manifesto da entrega
  ingestPhase <- Db("DI_INGEST_MANIFEST", exibirTabela = FALSE) |>
    filter(
      ID_DI_INGEST_RUN == !!profileColumn$ID_DI_INGEST_RUN,
      ID_DI_INGEST_MANIFEST == !!profileColumn$ID_DI_INGEST_MANIFEST
    ) |>
    DbPull("INGEST_PHASE")

  # Manifesto concluido
  isConcluded <- identical(ingestPhase, "CONCLUDED")

  # Interrompe quando o manifesto nao passou de LOADED para CONCLUDED
  if(!isConcluded){
    cli_abort("Manifesto {profileColumn$ID_DI_INGEST_MANIFEST} não foi concluído.")
  }

  ## Registra a entrega concluida no log do pipeline
  LoggerPipelineBlock(
    blockDescription = "Registra a entrega concluida no log do pipeline",
    TABLE_NAME = tableStats$TABLE_NAME,
    PARTITION_NAME = tableStats$PARTITION_NAME,
    ID_DI_INGEST_MANIFEST = profileColumn$ID_DI_INGEST_MANIFEST
  )

  ## Monta o manifesto concluido: chave da carga, tabela e chave do manifesto
  LoggerPipelineBlock("Monta o manifesto concluido: chave da carga, tabela e chave do manifesto")
  concludedManifest <- profileColumn |>
    select(TABLE_CODE, DATA_REFERENCIA, TABLE_NAME, ID_DI_INGEST_RUN, ID_DI_INGEST_MANIFEST)

  # Retorna o manifesto concluido
  return(concludedManifest)
}
####
## Fim
#
