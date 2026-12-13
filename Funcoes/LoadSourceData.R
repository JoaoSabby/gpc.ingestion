LoadSourceData <- function(sourceZip, sourceDataFile, sourceDataLayout){

  ## Preserva a ordem do arquivo na leitura, base da numeracao das linhas

  # Liga a preservacao da ordem de insercao
  DuckdbExecuteTemplate(
    fileTemplate = "duckdb_set_PRESERVE_INSERTION_ORDER.sql",
    tagsTemplate = list(tag_preserve_insertion_order = "TRUE")
  )

  # Desliga a preservacao ao sair, mesmo com erro
  on.exit(
    DuckdbExecuteTemplate(
      fileTemplate = "duckdb_set_PRESERVE_INSERTION_ORDER.sql",
      tagsTemplate = list(tag_preserve_insertion_order = "FALSE")
    ),
    add = TRUE
  )

  ## Define os nomes da carga bruta

  # Nome do TXT para o log e as mensagens
  sourceFileName <- sourceDataFile$SOURCE_FILE

  # Nome da tabela bruta no catalogo qk
  rawTableName <- paste0(sourceZip$TABLE_NAME, "_RAW")

  # Campo de cada posicao como coluna VARCHAR com o nome do layout, na ordem do arquivo
  columnExpressions <- glue(
    'FIELDS[{seq_along(sourceDataLayout$COLUMN_NAME)}] AS "{sourceDataLayout$COLUMN_NAME}"'
  )

  ## Carrega o TXT da tabela na tabela bruta do catalogo qk

  # Recria a tabela bruta: uma linha por linha fisica do TXT, numerada, com os campos
  # separados nas colunas do layout; byte fora de UTF-8 interrompe a leitura
  tryCatch(
    expr = DuckdbExecuteTemplate(
      fileTemplate = "duckdb_create_TABLE_RAW.sql",
      tagsTemplate = list(
        tag_table_name = sourceZip$TABLE_NAME,
        tag_txt_file_path = sourceDataFile$FILE_PATH,
        tag_line_delimiter = intToUtf8(31L),
        tag_field_delimiter = ";",
        tag_column_expressions = stri_flatten(columnExpressions, collapse = ",\n  ")
      )
    ),
    error = function(loadError){
      cli_abort(
        "Falha na carga do TXT {.file {sourceFileName}}, que deve estar em UTF-8.",
        parent = loadError
      )
    }
  )

  ## Confere a carga bruta com a contagem independente do TXT e com o layout (R1)

  # Linhas carregadas e numero da ultima linha na tabela bruta
  rawCount <- tbl(DuckdbConnection(), I(paste0("qk.main.", rawTableName))) |>
    summarise(
      N_ROWS = n(),
      N_LAST_LINE = coalesce(max(LINE_NUMBER, na.rm = TRUE), 0L)
    ) |>
    collect()

  # Linhas carregadas na tabela bruta
  rowCount <- as.integer64(rawCount$N_ROWS)

  # Numero da ultima linha carregada
  lastLine <- as.integer64(rawCount$N_LAST_LINE)

  # Linhas do TXT contadas pelo sistema operacional
  fileLineCount <- CountLinesTxt(sourceDataFile$FILE_PATH)

  # TXT sem linhas
  isEmptyFile <- (rowCount == 0L)

  # Lacuna na numeracao das linhas carregadas
  hasLineGap <- (rowCount != lastLine)

  # Linhas carregadas diferentes das linhas do TXT
  hasLineDifference <- (rowCount != fileLineCount)

  # Total de registros informado no rodape do layout
  recordCount <- sourceDataLayout$RECORD_COUNT[1L]

  # Linhas carregadas diferentes do total do layout
  hasRecordDifference <- (rowCount != recordCount)

  # Interrompe quando o TXT esta vazio, a numeracao tem lacuna ou a carga diverge do TXT
  # ou do layout
  if(isEmptyFile || hasLineGap || hasLineDifference || hasRecordDifference){
    cli_abort(paste(
      "R1: carregadas {rowCount} linhas, última {lastLine}, TXT com {fileLineCount} linhas,",
      "layout com {recordCount} registros."
    ))
  }

  ## Registra a carga bruta no log do pipeline
  log_info(
    SOURCE_FILE = sourceFileName,
    RAW_TABLE = rawTableName,
    TOTAL_ROW_COUNT = rowCount,
    FILE_LINE_COUNT = fileLineCount,
    RECORD_COUNT = recordCount
  )

  ## Monta a tabela bruta: chave da carga, tabela bruta e linhas carregadas
  rawTable <- tibble(
    TABLE_CODE = sourceZip$TABLE_CODE,
    DATA_REFERENCIA = sourceZip$DATA_REFERENCIA,
    TABLE_NAME = sourceZip$TABLE_NAME,
    RAW_TABLE = rawTableName,
    TOTAL_ROW_COUNT = rowCount
  )

  # Retorna a chave da carga e a tabela bruta
  return(rawTable)
}
####
## Fim
#
