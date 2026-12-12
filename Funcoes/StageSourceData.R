StageSourceData <- function(sourceDataFile, sourceLayout, ingestionContext){

  ## Monta as tags da leitura do arquivo de dados

  # Tabela de destino do evento
  tableName <- ingestionContext$TABLE_NAME

  # Uma coluna VARCHAR por campo do layout, na ordem do arquivo
  columnExpressions <- glue('FIELDS[{seq_along(sourceLayout)}] AS "{sourceLayout}"')

  # Tags comuns as leituras em UTF-8 e em CP1252
  stageTags <- list(
    tag_table_name = tableName,
    tag_txt_file_path = sourceDataFile$FILE_PATH,
    tag_line_delimiter = intToUtf8(31L),
    tag_field_delimiter = ";",
    tag_column_expressions = str_flatten(columnExpressions, collapse = ",\n  ")
  )

  ## Le o arquivo em UTF-8; somente erro de codificacao leva a releitura em CP1252

  # Leitura em UTF-8; erro de codificacao devolve FALSE e qualquer outro erro e repassado
  isUtf8File <- tryCatch(
    expr = {
      DuckdbExecute(
        TemplateRender(
          fileTemplate = "duckdb_create_TABLE_STAGE.sql",
          tagsTemplate = c(stageTags, list(tag_file_encoding = "utf-8"))
        )
      )
      TRUE
    },
    error = function(readError){
      isEncodingError <- grepl("invalid unicode", conditionMessage(readError), ignore.case = TRUE)
      if(!isEncodingError){
        cli_abort("Falha na leitura de {.file {sourceDataFile$SOURCE_FILE}}.", parent = readError)
      }
      FALSE
    }
  )

  # Codificacao do arquivo quando a leitura em UTF-8 funcionou
  fileEncoding <- "UTF-8"

  # Releitura em CP1252 quando o arquivo nao e UTF-8
  if(!isUtf8File){
    fileEncoding <- "CP1252"
    DuckdbExecute(
      TemplateRender(
        fileTemplate = "duckdb_create_TABLE_STAGE.sql",
        tagsTemplate = c(stageTags, list(tag_file_encoding = "CP1252"))
      )
    )
  }

  ## R1: linhas consecutivas de 1 ate a ultima, arquivo nao vazio

  # Tabela de stage gravada no catalogo qk
  stageTable <- paste0(tableName, "_STAGE")

  # Quantidade de linhas lidas e numero da ultima linha
  stageCount <- tbl(DuckdbConnection(), I(paste0("qk.main.", stageTable))) |>
    summarise(
      N_ROWS = n(),
      N_LAST_LINE = coalesce(max(LINE_NUMBER, na.rm = TRUE), 0)
    ) |>
    collect()

  # Quantidade de linhas lidas
  nRows <- as.numeric(stageCount$N_ROWS)

  # Numero da ultima linha lida
  nLastLine <- as.numeric(stageCount$N_LAST_LINE)

  # Interrompe quando o arquivo esta vazio ou ha lacuna na numeracao
  if(nRows == 0 || nRows != nLastLine){
    cli_abort("R1: linhas lidas ({nRows}) diferem da ultima linha ({nLastLine}) ou arquivo vazio.")
  }

  ## Descreve o stage e os dados do arquivo para o manifesto
  stageDescription <- list(
    TABLE_NAME = tableName,
    STAGE_TABLE = stageTable,
    MANIFEST = list(
      SOURCE_FILE = sourceDataFile$SOURCE_FILE,
      FILE_SHA256 = sourceDataFile$FILE_SHA256,
      FILE_SIZE_BYTES = sourceDataFile$FILE_SIZE_BYTES,
      FILE_ENCODING = fileEncoding,
      TOTAL_ROW_COUNT = nRows
    )
  )

  # Retorna a descricao do stage
  return(stageDescription)
}
####
## Fim
#
