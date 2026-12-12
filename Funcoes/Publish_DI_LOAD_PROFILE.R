Publish_DI_LOAD_PROFILE <- function(batchProfile, loadManifest, ingestionContext){

  ## Conta o perfil ja gravado para o manifesto

  # Manifesto do evento
  manifestId <- loadManifest$ID_DI_LOAD_MANIFEST

  # Colunas do perfil gravadas para o manifesto
  nProfile <- Db("DI_LOAD_PROFILE", exibirTabela = FALSE) |>
    filter(ID_DI_LOAD_MANIFEST == !!manifestId) |>
    count() |>
    pull(n) |>
    as.numeric()

  ## Substitui o perfil do mes da tabela; o historico das cargas fica nos manifestos

  # Tags do mes e da tabela
  monthTags <- list(
    tag_data_reference_date = as.character(as.Date(ingestionContext$DATA_REFERENCIA)),
    tag_table_name = ingestionContext$TABLE_NAME
  )

  # View temporaria com o perfil do lote, nomeada pelo manifesto
  profileView <- paste0("PROFILE_", str_replace_all(manifestId, fixed("-"), "_"))

  # Perfil ainda nao gravado: remove o perfil anterior do mes e grava o do lote
  if(nProfile == 0){
    DuckdbOracleExecute(
      TemplateRender(
        fileTemplate = "oracle_delete_DI_LOAD_PROFILE_MONTH.sql",
        tagsTemplate = monthTags
      )
    )
    duckdb_register(DuckdbConnection(), profileView, batchProfile)
    on.exit(duckdb_unregister(DuckdbConnection(), profileView), add = TRUE)
    DuckdbExecute(
      TemplateRender(
        fileTemplate = "duckdb_insert_DI_LOAD_PROFILE.sql",
        tagsTemplate = c(
          list(tag_manifest_id = manifestId),
          monthTags,
          list(tag_profile_view = profileView)
        )
      )
    )
    nProfile <- Db("DI_LOAD_PROFILE", exibirTabela = FALSE) |>
      filter(ID_DI_LOAD_MANIFEST == !!manifestId) |>
      count() |>
      pull(n) |>
      as.numeric()
  }

  # Interrompe quando o perfil gravado nao tem uma linha por coluna do lote
  if(nProfile != nrow(batchProfile)){
    cli_abort("Perfil com {nProfile} colunas; esperado {nrow(batchProfile)}.")
  }

  ## Descreve o perfil gravado
  loadProfile <- list(
    ID_DI_LOAD_MANIFEST = manifestId,
    PROFILE_COLUMN_COUNT = nProfile
  )

  # Retorna o manifesto e a quantidade de colunas do perfil
  return(loadProfile)
}
####
## Fim
#
