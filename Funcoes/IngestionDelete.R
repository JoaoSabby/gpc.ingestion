IngestionDelete <- function(tableName){

  ## Localiza o codigo da tabela no mapping
  tableCode <- Db("DI_INGEST_MAPPING", exibirTabela = FALSE) |>
    filter(TABLE_NAME == !!tableName) |>
    pull(TABLE_CODE)

  # Interrompe quando a tabela nao esta no mapping
  if(length(tableCode) == 0L){
    cli_abort("Tabela {.val {tableName}} não está no DI_INGEST_MAPPING.")
  }

  ## Localiza o ultimo manifesto da tabela; o UUIDv7 ordena pelo tempo
  lastManifest <- Db("DI_INGEST_MANIFEST", exibirTabela = FALSE) |>
    filter(TABLE_CODE == !!tableCode) |>
    select(ID_DI_INGEST_RUN, ID_DI_INGEST_MANIFEST) |>
    arrange(desc(ID_DI_INGEST_MANIFEST)) |>
    head(1L) |>
    collect()

  # Encerra quando a tabela nao tem manifesto
  if(nrow(lastManifest) == 0L){
    return(FALSE)
  }

  ## Apaga os filhos e o manifesto numa unica transacao
  DuckdbOracleExecuteTemplate(
    fileTemplate = "oracle_delete_DI_INGEST_MANIFEST.sql",
    tagsTemplate = list(
      tag_ingest_run_id = lastManifest$ID_DI_INGEST_RUN,
      tag_manifest_id = lastManifest$ID_DI_INGEST_MANIFEST
    )
  )

  # Retorna TRUE quando o manifesto foi apagado
  return(invisible(TRUE))
}
####
## Fim
#
