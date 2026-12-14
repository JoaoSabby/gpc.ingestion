#' @title Apagar a última entrega de uma tabela
#'
#' @usage
#' IngestionDelete(tableName)
#'
#' @description
#' Apaga o último manifesto da tabela e os registros ligados a ele, numa única
#' transação no Oracle.
#'
#' @details
#' A tabela é localizada pelo nome na \code{BDQ.DI_INGEST_MAPPING}. O último manifesto
#' é o de maior \code{ID_DI_INGEST_MANIFEST}, pois o UUIDv7 é ordenado pelo tempo. A
#' remoção é feita por \code{oracle_delete_DI_INGEST_MANIFEST.sql}, num bloco PL/SQL.
#'
#' Função de manutenção: não é chamada pelo pipeline. Tabela fora do mapeamento
#' interrompe com erro.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(IngestionDelete, code = FALSE), "IngestionDelete")`
#'
#' @param tableName Texto escalar com o nome da tabela no Oracle.
#'
#' @return \code{TRUE}, de forma invisível, quando o manifesto foi apagado;
#'   \code{FALSE} quando a tabela não tem manifesto.
#'
#' @seealso \code{\link{CreateManifest}}, \code{\link{IsIngestionTableLoaded}}
#'
#' @references
#' Oracle Database 19c PL/SQL Language Reference: Static SQL.
#' \url{https://docs.oracle.com/en/database/oracle/oracle-database/19/lnpls/static-sql.html}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' IngestionDelete("TST_CONTA")
#' }
#'
#' @export
IngestionDelete <- function(tableName){

  ## Localiza o codigo da tabela no mapping
  tableCode <- Db("DI_INGEST_MAPPING", exibirTabela = FALSE) |>
    filter(TABLE_NAME == !!tableName) |>
    pull(TABLE_CODE)

  # Interrompe quando a tabela nao esta no mapping
  if(length(tableCode) == 0L){
    cli_abort("Tabela {.val {tableName}} não está no DI_INGEST_MAPPING.")
  }

  ## Localiza o ultimo manifesto da tabela; o UUIDv7 ordena pelo tempo
  lastManifest <- Db("DI_INGEST_MANIFEST", exibirTabela = FALSE) |>
    filter(TABLE_CODE == !!tableCode) |>
    select(ID_DI_INGEST_RUN, ID_DI_INGEST_MANIFEST) |>
    arrange(desc(ID_DI_INGEST_MANIFEST)) |>
    head(1L) |>
    collect()

  # Encerra quando a tabela nao tem manifesto
  if(nrow(lastManifest) == 0L){
    return(FALSE)
  }

  ## Apaga os filhos e o manifesto numa unica transacao
  DuckdbOracleExecuteTemplate(
    fileTemplate = "oracle_delete_DI_INGEST_MANIFEST.sql",
    tagsTemplate = list(
      tag_ingest_run_id = lastManifest$ID_DI_INGEST_RUN,
      tag_manifest_id = lastManifest$ID_DI_INGEST_MANIFEST
    )
  )

  # Retorna TRUE quando o manifesto foi apagado
  return(invisible(TRUE))
}
####
## Fim
#
