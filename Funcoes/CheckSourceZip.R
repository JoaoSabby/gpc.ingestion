CheckSourceZip <- function(){

  ## Identifica a tabela e o mes da carga em andamento
  ingestionTable <- ConfigGet("ingestion_table")

  # Codigo da tabela, que inicia o nome dos arquivos no ZIP
  tableCode <- ingestionTable$TABLE_CODE

  # Mes de referencia da carga
  dataReferencia <- as_date(ingestionTable$DATA_REFERENCIA)

  # Caminho do ZIP de origem
  sourceZip <- ingestionTable$SOURCE_ZIP

  # Nome do ZIP para as mensagens
  zipName <- basename(sourceZip)

  ## Confere a existencia do ZIP de origem

  # ZIP presente no caminho registrado
  isSourceZip <- file.exists(sourceZip)

  # Interrompe quando o ZIP nao existe
  if(!isSourceZip){
    cli_abort("ZIP inexistente: {.path {sourceZip}}.")
  }

  ## Confere os arquivos de dados e de layout da tabela dentro do ZIP

  # Mes de referencia no formato AAAAMMDD dos nomes de arquivo
  referenceText <- str_remove_all(as.character(dataReferencia), "-")

  # Nome do arquivo de dados pelo padrao do config.yaml
  dataEntry <- glue(
    ConfigGet("data_file_name"),
    table_code      = str_to_lower(tableCode),
    data_referencia = referenceText
  )

  # Nome do arquivo de layout pelo padrao do config.yaml
  layoutEntry <- glue(
    ConfigGet("layout_file_name"),
    table_code      = str_to_lower(tableCode),
    data_referencia = referenceText
  )

  # Nomes dos arquivos contidos no ZIP, lidos do indice sem descompactar
  zipEntries <- zip_list(sourceZip)$filename

  # Arquivo de dados presente no ZIP
  hasDataEntry <- (dataEntry %in% zipEntries)

  # Arquivo de layout presente no ZIP
  hasLayoutEntry <- (layoutEntry %in% zipEntries)

  # Interrompe quando o ZIP nao tem o arquivo de dados da tabela
  if(!hasDataEntry){
    cli_abort("ZIP {.file {zipName}} sem o arquivo de dados {.file {dataEntry}}.")
  }

  # Interrompe quando o ZIP nao tem o arquivo de layout da tabela
  if(!hasLayoutEntry){
    cli_abort("ZIP {.file {zipName}} sem o arquivo de layout {.file {layoutEntry}}.")
  }

  ## Registra as dependencias conferidas no log do pipeline
  log_info(
    SOURCE_ZIP   = sourceZip,
    DATA_ENTRY   = dataEntry,
    LAYOUT_ENTRY = layoutEntry
  )

  ## Monta o lote da carga: tabela, mes, modo de carga, ZIP e arquivos do ZIP
  sourceBatch <- tibble(
    TABLE_CODE      = tableCode,
    TABLE_NAME      = ingestionTable$TABLE_NAME,
    DATA_REFERENCIA = dataReferencia,
    LOAD_MODE       = ingestionTable$LOAD_MODE,
    SOURCE_ZIP      = sourceZip,
    DATA_ENTRY      = as.character(dataEntry),
    LAYOUT_ENTRY    = as.character(layoutEntry)
  )

  # Retorna o lote da carga
  return(sourceBatch)
}
####
## Fim
#
