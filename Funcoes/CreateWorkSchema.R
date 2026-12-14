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
