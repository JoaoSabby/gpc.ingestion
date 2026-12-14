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
