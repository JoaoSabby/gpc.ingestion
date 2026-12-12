Publish_DQ_PROFILE_COLUMN <- function(batchProfile, ingestManifest){

  ## Registra o perfil do lote no DuckDB como view temporaria

  # View nomeada pelo manifesto
  profileView <- paste0(
    "PROFILE_",
    str_replace_all(ingestManifest$ID_DI_INGEST_MANIFEST, fixed("-"), "_")
  )

  # Registra o perfil e o remove ao sair
  duckdb_register(DuckdbConnection(), profileView, batchProfile)
  on.exit(duckdb_unregister(DuckdbConnection(), profileView), add = TRUE)

  ## Grava o perfil vinculado ao manifesto
  DuckdbExecuteTemplate(
    fileTemplate = "duckdb_insert_DQ_PROFILE_COLUMN.sql",
    tagsTemplate = list(
      tag_ingest_run_id = ingestManifest$ID_DI_INGEST_RUN,
      tag_manifest_id   = ingestManifest$ID_DI_INGEST_MANIFEST,
      tag_profile_view  = profileView
    )
  )

  ## Confere o perfil gravado

  # Colunas do perfil gravadas para o manifesto
  profileCount <- Db("DQ_PROFILE_COLUMN", exibirTabela = FALSE) |>
    filter(
      ID_DI_INGEST_RUN == !!ingestManifest$ID_DI_INGEST_RUN,
      ID_DI_INGEST_MANIFEST == !!ingestManifest$ID_DI_INGEST_MANIFEST
    ) |>
    count() |>
    pull(n) |>
    as.numeric()

  # Colunas do lote
  batchColumns <- nrow(batchProfile)

  # Interrompe quando o perfil gravado nao tem uma linha por coluna do lote
  if(profileCount != batchColumns){
    cli_abort("Perfil com {profileCount} colunas; esperado {batchColumns}.")
  }

  ## Descreve o perfil gravado
  profileColumn <- c(
    ingestManifest,
    list(PROFILE_COLUMN_COUNT = profileCount)
  )

  # Retorna o manifesto e a quantidade de colunas do perfil
  return(profileColumn)
}
####
## Fim
#
