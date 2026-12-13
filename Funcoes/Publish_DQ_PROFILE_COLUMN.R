Publish_DQ_PROFILE_COLUMN <- function(tableProfile, ingestManifest){

  ## Registra o perfil da tabela no DuckDB como view temporaria

  # View nomeada pelo manifesto
  profileView <- paste0(
    "PROFILE_",
    str_replace_all(ingestManifest$ID_DI_INGEST_MANIFEST, fixed("-"), "_")
  )

  # Registra o perfil e o remove ao sair
  duckdb_register(DuckdbConnection(), profileView, tableProfile)
  on.exit(duckdb_unregister(DuckdbConnection(), profileView), add = TRUE)

  ## Grava o perfil vinculado ao manifesto
  DuckdbExecuteTemplate(
    fileTemplate = "duckdb_insert_DQ_PROFILE_COLUMN.sql",
    tagsTemplate = list(
      tag_ingest_run_id = ingestManifest$ID_DI_INGEST_RUN,
      tag_manifest_id = ingestManifest$ID_DI_INGEST_MANIFEST,
      tag_profile_view = profileView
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

  # Colunas da tabela
  tableColumns <- nrow(tableProfile)

  # Interrompe quando o perfil gravado nao tem uma linha por coluna da tabela
  if(profileCount != tableColumns){
    cli_abort("Perfil com {profileCount} colunas; esperado {tableColumns}.")
  }

  ## Descreve o perfil gravado
  profileColumn <- mutate(
    ingestManifest,
    PROFILE_COLUMN_COUNT = profileCount
  )

  # Retorna o manifesto e a quantidade de colunas do perfil
  return(profileColumn)
}
####
## Fim
#
