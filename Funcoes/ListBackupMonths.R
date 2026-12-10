ListBackupMonths <- function(tableName, dataReferencia, pipelineConfig){

  ## Mapeamento da tabela informada
  tableMapping <- DuckdbGetQuery(TemplateRead(fileTemplate = "duckdb_select_DI_LOAD_MAPPING.sql"))
  tableMapping <- tableMapping[tableMapping$TABLE_NAME == toupper(tableName), , drop = FALSE]
  if(nrow(tableMapping) != 1L){
    cli_abort(
      "Tabela {.val {tableName}} nao qualificada em {.val DI_LOAD_MAPPING}.",
      call = caller_env()
    )
  }

  ## Meses do backup com o ZIP do lote da tabela
  monthFolders <- list.files(pipelineConfig$path_backup, pattern = "^[0-9]{8}$")
  sourceZips <- file.path(
    pipelineConfig$path_backup, monthFolders,
    sprintf(pipelineConfig$zip_name_format, tableMapping$BATCH_NUM, monthFolders)
  )
  backupMonthList <- data.frame(
    DATA_REFERENCIA = as.Date(monthFolders, "%Y%m%d"),
    SOURCE_ZIP = sourceZips
  )
  backupMonthList <- backupMonthList[file.exists(sourceZips), , drop = FALSE]
  backupMonthList <- backupMonthList[order(backupMonthList$DATA_REFERENCIA), , drop = FALSE]

  ## Mes informado; sem mes, todos no APPEND e o ultimo no UPSERT
  hasMonth <- !is.null(dataReferencia)
  if(hasMonth){
    isMonth <- backupMonthList$DATA_REFERENCIA == as.Date(dataReferencia)
    backupMonthList <- backupMonthList[isMonth, , drop = FALSE]
  }
  if(!hasMonth && identical(tableMapping$LOAD_MODE, "UPSERT")){
    backupMonthList <- tail(backupMonthList, 1L)
  }
  if(nrow(backupMonthList) == 0L){
    cli_abort(
      "Nenhum ZIP de backup para {.val {tableName}} em {.path {pipelineConfig$path_backup}}.",
      call = caller_env())
  }

  ## Uma linha por mes, com os dados do mapeamento
  cbind(
    tableMapping[rep(1L, nrow(backupMonthList)), , drop = FALSE], backupMonthList,
    row.names = NULL
  )
}
####
## Fim
#
