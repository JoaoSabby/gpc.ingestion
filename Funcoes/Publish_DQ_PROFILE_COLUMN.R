Publish_DQ_PROFILE_COLUMN <- function(columnProfile, valueProfile, ingestManifest){

  ## Registra as estatisticas e as frequencias no DuckDB como views temporarias

  # Nome das views, proprio da tabela
  profileView <- paste0(ingestManifest$TABLE_NAME, "_PROFILE")

  # Registra as estatisticas e as remove ao sair
  duckdb_register(DuckdbConnection(), paste0(profileView, "_COLUMN"), columnProfile)
  on.exit(duckdb_unregister(DuckdbConnection(), paste0(profileView, "_COLUMN")), add = TRUE)

  # Registra as frequencias e as remove ao sair
  duckdb_register(DuckdbConnection(), paste0(profileView, "_VALUE"), valueProfile)
  on.exit(duckdb_unregister(DuckdbConnection(), paste0(profileView, "_VALUE")), add = TRUE)

  ## Grava o perfil, uma linha por coluna, vinculado ao manifesto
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
  profileColumnCount <- Db("DQ_PROFILE_COLUMN", exibirTabela = FALSE) |>
    filter(ID_DI_INGEST_MANIFEST == !!ingestManifest$ID_DI_INGEST_MANIFEST) |>
    count() |>
    pull(n) |>
    as.integer64()

  # Interrompe quando o perfil gravado nao tem uma linha por coluna da tabela
  if(profileColumnCount != nrow(columnProfile)){
    cli_abort("Perfil com {profileColumnCount} colunas; esperado {nrow(columnProfile)}.")
  }

  ## Monta o perfil gravado: chave da carga, tabela e colunas do perfil
  profileColumn <- ingestManifest |>
    select(TABLE_CODE, DATA_REFERENCIA, TABLE_NAME) |>
    mutate(PROFILE_COLUMN_COUNT = profileColumnCount)

  # Retorna o perfil gravado
  return(profileColumn)
}
####
## Fim
#
