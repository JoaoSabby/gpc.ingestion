LoadSourceDataLayout <- function(sourceLayoutFile){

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

  ## Le as colunas do layout e o total de registros do rodape, ja tratados pelo DuckDB

  # Nomes na ordem do arquivo, sem acentos, sem espacos nas pontas, em maiusculas e com
  # sufixo _1, _2, ... em cada ocorrencia de nome repetido; formato das datas no padrao do
  # strptime; QTD TOTAL DE REGISTROS repetida em todas as linhas
  layoutTable <- DuckdbGetQueryTemplate(
    fileTemplate = "duckdb_select_LAYOUT_FILE.sql",
    tagsTemplate = list(
      tag_layout_file_path = sourceLayoutFile$FILE_PATH,
      tag_line_delimiter = intToUtf8(31L)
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

  # Posicoes fora da sequencia 1 a n na ordem do arquivo: linha de coluna ilegivel,
  # repetida ou fora de ordem
  hasPositionGap <- !identical(layoutTable$COLUMN_POSITION, seq_along(columnNames))

  # Interrompe quando a posicao das colunas nao confere com a ordem do arquivo
  if(hasPositionGap){
    cli_abort("Posições do layout {.file {layoutFileName}} fora da sequência 1 a n.")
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

  # Nomes reservados pelas colunas tecnicas da tabela bruta e da view tipada
  reservedNames <- columnNames[
    columnNames %in% c("LINE_NUMBER", "FIELD_COUNT") | grepl("__SOURCE$", columnNames)
  ]

  # Layout com nomes reservados
  hasReservedNames <- (length(reservedNames) > 0L)

  # Interrompe quando ha nomes reservados, que colidiriam com as colunas tecnicas
  if(hasReservedNames){
    cli_abort("Nomes reservados no layout {.file {layoutFileName}}: {.val {reservedNames}}.")
  }

  ## Valida o formato das datas, que entra no SQL da tipagem

  # Formatos com algo alem de %Y, %m, %d, %H, %M, %S, %f e dos separadores / : . - e espaco
  invalidFormats <- layoutTable$DATE_FORMAT[
    !is.na(layoutTable$DATE_FORMAT) &
      !grepl("^(%[YmdHMSf]|[/:. -])+$", layoutTable$DATE_FORMAT)
  ]

  # Layout com formato de data nao previsto
  hasInvalidFormats <- (length(invalidFormats) > 0L)

  # Interrompe quando ha formato de data nao previsto
  if(hasInvalidFormats){
    cli_abort("FORMATO não previsto no layout {.file {layoutFileName}}: {.val {invalidFormats}}.")
  }

  ## Valida o total de registros do rodape

  # Layout sem a linha QTD TOTAL DE REGISTROS
  isMissingRecordCount <- anyNA(layoutTable$RECORD_COUNT)

  # Interrompe quando o rodape nao informa o total de registros
  if(isMissingRecordCount){
    cli_abort("Layout sem QTD TOTAL DE REGISTROS: {.file {layoutFileName}}.")
  }

  ## Monta as colunas do arquivo de dados, uma linha por coluna, com a chave da carga
  sourceDataLayout <- tibble(
    TABLE_CODE = sourceLayoutFile$TABLE_CODE,
    DATA_REFERENCIA = sourceLayoutFile$DATA_REFERENCIA,
    COLUMN_NAME = columnNames,
    DATE_FORMAT = layoutTable$DATE_FORMAT,
    RECORD_COUNT = as.integer64(layoutTable$RECORD_COUNT)
  )

  # Retorna a chave da carga e as colunas na ordem do arquivo de dados
  return(sourceDataLayout)
}
####
## Fim
#
