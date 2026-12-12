ComposeBackupTableList <- function(tableName, dataReferencia){

  ## Mapeamento da tabela informada
  ingestionTableList <- Db("DI_LOAD_MAPPING", exibirTabela = FALSE) |>
    filter(
      LIFECYCLE_STAGE == "QUALIFIED",
      TABLE_NAME == !!str_to_upper(tableName)
    ) |>
    select(BATCH_NUM, TABLE_CODE, TABLE_NAME, LOAD_MODE) |>
    collect()

  # Interrompe quando a tabela nao esta qualificada no mapeamento
  if(nrow(ingestionTableList) != 1L){
    cli_abort(
      "Tabela {.val {tableName}} não qualificada em {.val DI_LOAD_MAPPING}.",
      call = caller_env()
    )
  }

  ## Lista os ZIPs do backup do lote da tabela, um por mes

  # Pasta do backup
  pathBackup <- ConfigGet("path_backup")

  # ZIPs das subpastas do backup (AAAAMMDD) no padrao de nome do projeto
  backupZips <- list.files(
    path = pathBackup,
    pattern = ConfigGet("zip_name_regex"),
    recursive = TRUE,
    full.names = TRUE
  )

  # Grupos do padrao: 1 = lote, 2 = data de referencia AAAAMMDD
  zipNameParts <- str_match(basename(backupZips), ConfigGet("zip_name_regex"))

  # Um mes por linha, so os ZIPs do lote da tabela, em ordem
  backupMonths <- tibble(
    BATCH_NUM = as.integer(zipNameParts[, 2L]),
    DATA_REFERENCIA = ymd(zipNameParts[, 3L]),
    SOURCE_ZIP = backupZips
  ) |>
    filter(BATCH_NUM == ingestionTableList$BATCH_NUM) |>
    arrange(DATA_REFERENCIA)

  ## Seleciona os meses da recarga

  # Mes informado: so ele
  if(!is.null(dataReferencia)){
    backupMonths <- backupMonths |>
      filter(DATA_REFERENCIA == as.Date(dataReferencia))
  }

  # Recarga sem mes informado
  isAllMonths <- is.null(dataReferencia)

  # Tabela em carga total
  isUpsert <- identical(ingestionTableList$LOAD_MODE, "UPSERT")

  # Sem mes no UPSERT: so o ultimo, porque a carga total substitui a tabela inteira
  if(isAllMonths && isUpsert){
    backupMonths <- tail(backupMonths, 1L)
  }

  # Interrompe quando nao ha ZIP de backup para a tabela
  if(nrow(backupMonths) == 0L){
    cli_abort(
      "Nenhum ZIP de backup de {.val {tableName}} em {.path {pathBackup}}.",
      call = caller_env()
    )
  }

  ## Incorpora os meses do backup a tabela
  ingestionTableList <- ingestionTableList |>
    inner_join(backupMonths, by = "BATCH_NUM") |>
    select(DATA_REFERENCIA, everything())

  # Retorna uma linha por mes da tabela, em ordem
  return(ingestionTableList)
}
####
## Fim
#
