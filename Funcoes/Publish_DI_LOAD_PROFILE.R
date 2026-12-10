Publish_DI_LOAD_PROFILE <- function(batchProfile, loadManifest){

  ## Perfil ja gravado para o manifesto nao e repetido
  manifestTags <- list(tag_manifest_id = loadManifest$ID_DI_LOAD_MANIFEST)
  nProfile <- as.numeric(DuckdbOracleQuery(TemplateRender(
    fileTemplate = "oracle_select_DI_LOAD_PROFILE_COUNT.sql", tagsTemplate = manifestTags
  ))$N_PROFILE)

  ## Grava as estatisticas por coluna do lote
  if(nProfile == 0){
    DuckdbExecute(TemplateRender(
      fileTemplate = "duckdb_insert_DI_LOAD_PROFILE.sql",
      tagsTemplate = c(manifestTags, list(tag_table_name = batchProfile$TABLE_NAME))
    ))
    nProfile <- as.numeric(DuckdbOracleQuery(TemplateRender(
      fileTemplate = "oracle_select_DI_LOAD_PROFILE_COUNT.sql", tagsTemplate = manifestTags
    ))$N_PROFILE)
  }
  if(nProfile != batchProfile$COLUMN_COUNT){
    cli_abort("Perfil com {nProfile} colunas; esperado {batchProfile$COLUMN_COUNT}.")
  }

  list(ID_DI_LOAD_MANIFEST = loadManifest$ID_DI_LOAD_MANIFEST, PROFILE_COLUMN_COUNT = nProfile)
}
####
## Fim
#
