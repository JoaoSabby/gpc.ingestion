#' @title Apagar o que a carga criou
#'
#' @usage
#' DropWorkTables(concludedManifest)
#'
#' @description
#' Último nó do pipeline. Apaga o TXT extraído, o schema de trabalho `dk.INGESTION` e a
#' `BDQ.<TABELA>_STAGE` no Oracle.
#'
#' @details
#' A pasta `<store>/extracted_txt` é removida e conferida; se continuar existindo, a
#' função interrompe com erro. O schema é apagado com todas as suas tabelas
#' (`duckdb_drop_SCHEMA_INGESTION.sql`) e a `_STAGE` por
#' `oracle_drop_TABLE_STAGE.sql`. Roda depois do manifesto `CONCLUDED`, de modo que a
#' limpeza nunca apaga dados de uma carga não concluída.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(DropWorkTables, code = FALSE), "DropWorkTables")`
#'
#' @param concludedManifest `tibble` devolvido por \code{\link{PublishManifest}}, com
#'   `TABLE_NAME`.
#'
#' @return O próprio `concludedManifest`.
#'
#' @seealso \code{\link{CreateWorkSchema}}, \code{\link{CopyTableStageOracle}}
#'
#' @references
#' DuckDB 2.0 documentation: DROP statement.
#' \url{https://duckdb.org/docs/stable/sql/statements/drop}
#'
#' Oracle Database 19c SQL Language Reference: DROP TABLE.
#' \url{https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/DROP-TABLE.html}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' workTables <- DropWorkTables(concludedManifest = concludedManifest)
#' }
#'
#' @export
DropWorkTables <- function(concludedManifest){

  ## Remove a pasta dos TXT extraidos do ZIP
  LoggerPipelineBlock("Remove a pasta dos TXT extraidos do ZIP")

  # Pasta dos arquivos extraidos no store do pipeline
  pathExtract <- file.path(tar_path_store(), "extracted_txt")

  # Remove a pasta e os dois TXT
  unlink(
    x = pathExtract,
    recursive = TRUE
  )

  # Pasta ainda presente depois da remocao
  isExtractLeft <- dir.exists(pathExtract)

  # Interrompe quando a pasta dos TXT extraidos nao foi removida
  if(isExtractLeft){
    cli_abort("Pasta dos TXT extraídos não removida: {.path {pathExtract}}.")
  }

  ## Remove o schema de trabalho do motor de processamento, com todas as suas tabelas
  LoggerPipelineBlock(
    "Remove o schema de trabalho do motor de processamento, com todas as suas tabelas"
  )
  DuckdbExecuteTemplate(fileTemplate = "duckdb_drop_SCHEMA_INGESTION.sql")

  ## Remove a _STAGE da tabela no Oracle
  LoggerPipelineBlock("Remove a _STAGE da tabela no Oracle")
  DuckdbOracleExecuteTemplate(
    fileTemplate = "oracle_drop_TABLE_STAGE.sql",
    tagsTemplate = list(
      tag_table_name = concludedManifest$TABLE_NAME
    )
  )

  # Retorna a entrega concluida
  return(concludedManifest)
}
####
## Fim
#
