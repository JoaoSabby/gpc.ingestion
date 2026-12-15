#' @title Criar o schema de trabalho da carga
#'
#' @usage
#' CreateWorkSchema(sourceZip, sourceZipHash, targetTable)
#'
#' @description
#' Primeiro nó da fase Extraction. Cria o schema `dk.INGESTION`, onde ficam as tabelas
#' de trabalho da carga, e devolve a descrição da carga conferida na Verification.
#'
#' @details
#' Depende dos três nós da Verification, de modo que nenhuma extração começa antes de
#' todas as dependências serem conferidas. O schema é criado por
#' `duckdb_create_SCHEMA_INGESTION.sql` e apagado, com tudo o que contém, pela
#' \code{\link{DropWorkTables}} na Conclusion.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(CreateWorkSchema, code = FALSE), "CreateWorkSchema")`
#'
#' @param sourceZip `tibble` devolvido por \code{\link{CheckSourceZip}}.
#' @param sourceZipHash `tibble` devolvido por \code{\link{CheckSourceZipHash}}, com
#'   `ZIP_SHA256`.
#' @param targetTable `tibble` devolvido por \code{\link{CheckTableOracle}}.
#'
#' @return `sourceZip` acrescido de `ZIP_SHA256` e `WORK_SCHEMA`
#'   (`"dk.INGESTION"`).
#'
#' @seealso \code{\link{DropWorkTables}}, \code{\link{ExtractSourceDataFile}}
#'
#' @references
#' DuckDB 2.0 documentation: CREATE SCHEMA.
#' \url{https://duckdb.org/docs/stable/sql/statements/create_schema}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' workSchema <- CreateWorkSchema(
#'   sourceZip = sourceZip,
#'   sourceZipHash = sourceZipHash,
#'   targetTable = targetTable
#' )
#' }
#'
#' @export
CreateWorkSchema <- function(sourceZip, sourceZipHash, targetTable){

  ## Cria o schema das tabelas de trabalho no motor de processamento
  LoggerPipelineBlock("Cria o schema das tabelas de trabalho no motor de processamento")

  # Schema dk.INGESTION, mantido entre as tabelas e apagado na Conclusion; o USE vale so
  # para a sessao do worker, por isso as tabelas de trabalho sao sempre qualificadas
  DuckdbExecuteTemplate(fileTemplate = "duckdb_create_SCHEMA_INGESTION.sql")

  ## Registra o schema no log do pipeline
  LoggerPipelineBlock(
    blockDescription = "Registra o schema no log do pipeline",
    TABLE_NAME = targetTable$TABLE_NAME,
    WORK_SCHEMA = "dk.INGESTION"
  )

  ## Registra o ambiente de execucao no log do pipeline
  LoggerPipelineBlock("Registra o ambiente de execucao no log do pipeline")

  # Lancamento do R, sessao e versao dos bancos, uma vez por carga
  LoggerPipelineEnvironment()

  ## Monta a descricao da carga conferida na Verification: ZIP, hash e schema de trabalho
  LoggerPipelineBlock(
    "Monta a descricao da carga conferida na Verification: ZIP, hash e schema de trabalho"
  )
  workSchema <- sourceZip |>
    mutate(
      ZIP_SHA256 = sourceZipHash$ZIP_SHA256,
      WORK_SCHEMA = "dk.INGESTION"
    )

  # Retorna a descricao da carga com o hash do ZIP e o schema de trabalho
  return(workSchema)
}
####
## Fim
#
