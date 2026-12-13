LoadSourceDataLayout <- function(sourceLayoutFile){

  ## Le os nomes das colunas do layout, ja tratados pelo DuckDB

  # Nomes na ordem do arquivo, sem acentos, sem espacos nas pontas, em maiusculas e com
  # sufixo _1, _2, ... em cada ocorrencia de nome repetido
  layoutTable <- DuckdbGetQueryTemplate(
    fileTemplate = "duckdb_select_LAYOUT_FILE.sql",
    tagsTemplate = list(
      tag_layout_file_path = sourceLayoutFile$FILE_PATH,
      tag_line_delimiter   = intToUtf8(31L),
      tag_field_delimiter  = ";"
    )
  )

  # Nomes das colunas na ordem do arquivo de dados
  columnNames <- layoutTable$COLUMN_NAME

  ## Valida quantidade, repeticao e formato dos nomes

  # Nome do arquivo para as mensagens
  layoutFileName <- sourceLayoutFile$SOURCE_FILE

  # Layout sem colunas
  isEmptyLayout <- (length(columnNames) == 0L)

  # Interrompe quando o layout nao tem colunas
  if(isEmptyLayout){
    cli_abort("Layout sem colunas: {.file {layoutFileName}}.")
  }

  # Nomes ainda repetidos depois do sufixo, como COD, COD e COD_1
  duplicatedNames <- funique(columnNames[fduplicated(columnNames)])

  # Layout com nomes repetidos
  hasDuplicatedNames <- (length(duplicatedNames) > 0L)

  # Interrompe quando ha nomes repetidos, que o DuckDB renomearia sem avisar
  if(hasDuplicatedNames){
    cli_abort("Colunas repetidas no layout {.file {layoutFileName}}: {.val {duplicatedNames}}.")
  }

  # Nomes fora do padrao de identificador do Oracle
  invalidNames <- columnNames[!grepl("^[A-Z][A-Z0-9_#$]*$", columnNames)]

  # Layout com nomes invalidos
  hasInvalidNames <- (length(invalidNames) > 0L)

  # Interrompe quando ha nomes invalidos
  if(hasInvalidNames){
    cli_abort("Nomes inválidos no layout {.file {layoutFileName}}: {.val {invalidNames}}.")
  }

  ## Monta as colunas do arquivo de dados, uma linha por coluna, com a chave da carga
  sourceDataLayout <- tibble(
    TABLE_CODE      = sourceLayoutFile$TABLE_CODE,
    DATA_REFERENCIA = sourceLayoutFile$DATA_REFERENCIA,
    COLUMN_NAME     = columnNames
  )

  # Retorna a chave da carga e as colunas na ordem do arquivo de dados
  return(sourceDataLayout)
}
####
## Fim
#
