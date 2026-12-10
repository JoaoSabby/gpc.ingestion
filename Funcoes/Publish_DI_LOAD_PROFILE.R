Publish_DI_LOAD_PROFILE <- function(batchProfile, loadManifest, ingestionContext){

  ## Perfil ja gravado para o manifesto nao e repetido
  manifestTags <- list(tag_manifest_id = loadManifest$ID_DI_LOAD_MANIFEST)
  nProfile <- as.numeric(DuckdbOracleQuery(TemplateRender(
    fileTemplate = "oracle_select_DI_LOAD_PROFILE_COUNT.sql", tagsTemplate = manifestTags
  ))$N_PROFILE)

  ## Substitui o perfil do mes da tabela; o historico das cargas fica nos manifestos
  if(nProfile == 0){
    monthTags <- list(
      tag_data_reference_date = format(ingestionContext$DATA_REFERENCIA),
      tag_table_name = ingestionContext$TABLE_NAME
    )
    DuckdbOracleExecute(TemplateRender(
      fileTemplate = "oracle_delete_DI_LOAD_PROFILE_MONTH.sql", tagsTemplate = monthTags
    ))
    profileView <- sprintf("PROFILE_%s", gsub("-", "_", loadManifest$ID_DI_LOAD_MANIFEST))
    duckdb_register(DuckdbConnection(), profileView, batchProfile)
    on.exit(duckdb_unregister(DuckdbConnection(), profileView), add = TRUE)
    DuckdbExecute(TemplateRender(
      fileTemplate = "duckdb_insert_DI_LOAD_PROFILE.sql",
      tagsTemplate = c(manifestTags, monthTags, list(tag_profile_view = profileView))
    ))
    nProfile <- as.numeric(DuckdbOracleQuery(TemplateRender(
      fileTemplate = "oracle_select_DI_LOAD_PROFILE_COUNT.sql", tagsTemplate = manifestTags
    ))$N_PROFILE)
  }
  if(nProfile != nrow(batchProfile)){
    cli_abort("Perfil com {nProfile} colunas; esperado {nrow(batchProfile)}.")
  }

  list(ID_DI_LOAD_MANIFEST = loadManifest$ID_DI_LOAD_MANIFEST, PROFILE_COLUMN_COUNT = nProfile)
}
####
## Fim
#
