StageSourceData <- function(sourceDataFile, sourceLayout){

  ## Le a tabela do mes gravada pela IngestCurrent
  ingestionTable <- ConfigGet("ingestion_table")

  # Tabela de destino
  tableName <- ingestionTable$TABLE_NAME

  ## Monta as tags da leitura do arquivo de dados

  # Uma coluna VARCHAR por campo do layout, na ordem do arquivo
  columnExpressions <- glue('FIELDS[{seq_along(sourceLayout)}] AS "{sourceLayout}"')

  ## Le o arquivo UTF-8 para a tabela bruta do catalogo qk
  DuckdbExecuteTemplate(
    fileTemplate = "duckdb_create_TABLE_RAW.sql",
    tagsTemplate = list(
      tag_table_name         = tableName,
      tag_txt_file_path      = sourceDataFile$FILE_PATH,
      tag_line_delimiter     = intToUtf8(31L),
      tag_field_delimiter    = ";",
      tag_column_expressions = str_flatten(columnExpressions, collapse = ",\n  ")
    )
  )

  ## R1: linhas consecutivas de 1 ate a ultima, arquivo nao vazio

  # Tabela bruta gravada no catalogo qk
  rawTable <- paste0(tableName, "_RAW")

  # Quantidade de linhas lidas e numero da ultima linha
  rawCount <- tbl(DuckdbConnection(), I(paste0("qk.main.", rawTable))) |>
    summarise(
      N_ROWS      = n(),
      N_LAST_LINE = coalesce(max(LINE_NUMBER, na.rm = TRUE), 0)
    ) |>
    collect()

  # Quantidade de linhas lidas
  rowCount <- as.numeric(rawCount$N_ROWS)

  # Numero da ultima linha lida
  lastLine <- as.numeric(rawCount$N_LAST_LINE)

  # Arquivo sem linhas
  isEmptyFile <- rowCount == 0

  # Lacuna na numeracao das linhas
  hasLineGap <- rowCount != lastLine

  # Interrompe quando o arquivo esta vazio ou ha lacuna na numeracao
  if(isEmptyFile || hasLineGap){
    cli_abort(
      "R1: linhas lidas ({rowCount}) diferem da última linha ({lastLine}) ou arquivo vazio."
    )
  }

  ## Descreve o stage e os dados do arquivo para o manifesto
  stageTable <- list(
    TABLE_NAME  = tableName,
    STAGE_TABLE = rawTable,
    MANIFEST    = list(
      SOURCE_ZIP      = sourceDataFile$SOURCE_ZIP,
      ZIP_SHA256      = sourceDataFile$ZIP_SHA256,
      SOURCE_FILE     = sourceDataFile$SOURCE_FILE,
      FILE_SHA256     = sourceDataFile$FILE_SHA256,
      FILE_SIZE_BYTES = sourceDataFile$FILE_SIZE_BYTES,
      TOTAL_ROW_COUNT = rowCount
    )
  )

  # Retorna a descricao do stage
  return(stageTable)
}
####
## Fim
#
