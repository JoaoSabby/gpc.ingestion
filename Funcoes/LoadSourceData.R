#' @title Carregar o TXT de dados na tabela tipada do schema de trabalho
#'
#' @usage
#' LoadSourceData(ingestManifest, sourceDataFile, sourceDataLayout, tableStructure)
#'
#' @description
#' Lê o TXT de largura fixa pelo layout, monta em uma única tabela do schema de
#' trabalho do DuckDB o valor tipado de cada coluna e os apontamentos de cada linha, e
#' confere a carga com a contagem independente do arquivo e com o total do layout (R1).
#'
#' @details
#' A leitura preserva a ordem do arquivo (\code{preserve_insertion_order}), base da
#' numeração \code{LINE_NUMBER}; a opção é restaurada por \code{on.exit()}. O
#' tratamento de texto vale somente para as colunas \code{VARCHAR2} e \code{CHAR} do
#' dicionário do Oracle, nesta ordem: maiúsculas, remoção de acentos, troca de
#' caracteres fora do ASCII imprimível por espaço, compactação de espaços, remoção dos
#' espaços das pontas e vazio como nulo. A codificação é validada no texto bruto. Os
#' apontamentos por linha são \code{FIELD_COUNT}, \code{CONVERSION}, \code{ENCODING} e
#' \code{DATA_REFERENCIA}. No \code{APPEND}, a coluna \code{DATA_REFERENCIA} é
#' acrescentada quando o TXT não a traz. A contagem de linhas importadas é comparada
#' com \code{\link{CountLinesTxt}} e com \code{RECORD_COUNT} do layout; divergência
#' interrompe a carga.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(LoadSourceData, code = FALSE), "LoadSourceData")`
#'
#' @param ingestManifest \code{tibble} devolvido por \code{\link{CreateManifest}}, com
#'   a chave da carga, \code{TABLE_NAME}, \code{LOAD_MODE} e o manifesto.
#' @param sourceDataFile \code{tibble} devolvido por
#'   \code{\link{ExtractSourceDataFile}}, com o caminho do TXT extraído.
#' @param sourceDataLayout \code{tibble} devolvido por
#'   \code{\link{LoadSourceDataLayout}}, uma linha por coluna do arquivo.
#' @param tableStructure \code{tibble} devolvido por
#'   \code{\link{ReadTableStructureOracle}}, com os tipos das colunas no Oracle.
#'
#' @return \code{tibble} de uma linha com \code{TABLE_CODE}, \code{DATA_REFERENCIA},
#'   \code{TABLE_NAME}, \code{LOAD_MODE}, \code{ID_DI_INGEST_RUN},
#'   \code{ID_DI_INGEST_MANIFEST}, \code{SOURCE_TABLE} e \code{TOTAL_ROW_COUNT}
#'   (\code{integer64}).
#'
#' @seealso \code{\link{LoadSourceDataLayout}}, \code{\link{ValidateTableBatch}},
#'   \code{\link{CountLinesTxt}}
#'
#' @references
#' DuckDB Foundation. DuckDB Documentation: CSV Import e Text Functions.
#' \url{https://duckdb.org/docs/}
#'
#' ISO/IEC 8859-1:1998. Information technology: 8-bit single-byte coded graphic
#' character sets, Part 1: Latin alphabet No. 1.
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' sourceTable <- LoadSourceData(
#'   ingestManifest = ingestManifest,
#'   sourceDataFile = sourceDataFile,
#'   sourceDataLayout = sourceDataLayout,
#'   tableStructure = tableStructure
#' )
#' }
#'
#' @export
LoadSourceData <- function(ingestManifest, sourceDataFile, sourceDataLayout, tableStructure){

  ## Preserva a ordem do arquivo na leitura, base da numeracao das linhas
  LoggerPipelineBlock("Preserva a ordem do arquivo na leitura, base da numeracao das linhas")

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

  ## Define os nomes da carga
  LoggerPipelineBlock("Define os nomes da carga")

  # Nome do TXT para o log e as mensagens
  sourceFileName <- sourceDataFile$SOURCE_FILE

  # Tabela tipada no schema de trabalho
  sourceTableName <- paste0("dk.INGESTION.", ingestManifest$TABLE_NAME)

  # Colunas do layout entre aspas, na ordem do arquivo
  columnQuoted <- paste0('"', sourceDataLayout$COLUMN_NAME, '"')

  # Colunas de texto da tabela de destino (VARCHAR2 e CHAR), pelo dicionario do Oracle
  textColumns <- tableStructure$COLUMNS[[1L]] |>
    filter(TYPE_FAMILY == "TEXT") |>
    pull(COLUMN_NAME)

  # Coluna do layout que e texto no Oracle
  isTextColumn <- sourceDataLayout$COLUMN_NAME %in% textColumns

  # Tipo de cada coluna no DuckDB: texto do Oracle fica VARCHAR, as demais pelo layout
  duckdbTypes <- fifelse(
    test = isTextColumn,
    yes = "VARCHAR",
    no = sourceDataLayout$DUCKDB_TYPE
  )

  ## Monta o texto de origem de cada campo: o texto do Oracle segue bruto para a validacao
  ## de codificacao; os demais perdem os caracteres de controle e os espacos das pontas, e o
  ## campo vazio vira nulo
  LoggerPipelineBlock(paste(
    "Monta o texto de origem de cada campo: o texto do Oracle segue bruto para a validacao de",
    "codificacao; os demais perdem os caracteres de controle e os espacos das pontas, e o campo",
    "vazio vira nulo"
  ))

  # Texto de origem de cada campo, bruto no texto do Oracle e limpo nos demais
  sourceExpressions <- fifelse(
    test = isTextColumn,
    yes = paste0("FIELDS[", seq_along(columnQuoted), "] AS ", columnQuoted),
    no = paste0(
      "nullif(trim(regexp_replace(FIELDS[", seq_along(columnQuoted),
      "], '[[:cntrl:]]', '', 'g')), '') AS ", columnQuoted
    )
  )

  ## Monta o valor tipado de cada coluna
  LoggerPipelineBlock("Monta o valor tipado de cada coluna")

  # Formato da data no layout, no padrao do strptime
  dateFormats <- sourceDataLayout$DATE_FORMAT

  # Data e hora com a fracao de segundo cortada em seis digitos (microssegundos)
  datetimeSources <- paste0(
    "regexp_replace(", columnQuoted, ", '([.,][0-9]{6})[0-9]+', '\\1')"
  )

  # Texto do Oracle, nesta ordem: maiusculas; troca de acentuados, antes da limpeza para nao
  # perder a letra; numa unica passada, cada sequencia de espacos e de caracteres fora do
  # ASCII imprimivel (controles, tabulacao) vira um espaco, sem juntar palavras; pontas
  # aparadas; vazio vira nulo
  textExpressions <- paste0(
    "nullif(trim(regexp_replace(strip_accents(upper(", columnQuoted,
    ")), '[^!-~]+', ' ', 'g')), '')"
  )

  # Texto tratado so nas colunas de texto do Oracle; texto fora delas como lido; numero com
  # virgula ou ponto decimal; data e data e hora pelo FORMATO do layout
  typedExpressions <- fcase(
    isTextColumn,
    textExpressions,
    duckdbTypes == "VARCHAR",
    columnQuoted,
    duckdbTypes == "DATE",
    paste0("CAST(try_strptime(", columnQuoted, ", '", dateFormats, "') AS DATE)"),
    duckdbTypes == "TIMESTAMP",
    paste0("try_strptime(", datetimeSources, ", '", dateFormats, "')"),
    default = paste0("TRY_CAST(replace(", columnQuoted, ", ',', '.') AS ", duckdbTypes, ")")
  )

  ## Monta os apontamentos de cada coluna
  LoggerPipelineBlock("Monta os apontamentos de cada coluna")

  # Escala declarada no layout para os numeros
  dataScales <- sourceDataLayout$DATA_SCALE

  # Falha de conversao: valor nao nulo sem valor tipado, casas decimais nao nulas alem da
  # escala e fracao de segundo nao nula alem do sexto digito; texto com caractere de
  # substituicao (U+FFFD) ou ? entre letras no texto bruto, sinal de erro de codificacao;
  # texto fora das colunas de texto do Oracle sem apontamento
  findingConditions <- fcase(
    isTextColumn,
    paste0(
      "contains(", columnQuoted, ", chr(65533)) OR regexp_matches(", columnQuoted,
      ", '[[:alpha:]][?][[:alpha:]]')"
    ),
    duckdbTypes == "VARCHAR",
    "FALSE",
    duckdbTypes == "DATE",
    paste0(
      columnQuoted, " IS NOT NULL AND try_strptime(", columnQuoted, ", '", dateFormats,
      "') IS NULL"
    ),
    duckdbTypes == "TIMESTAMP",
    paste0(
      columnQuoted, " IS NOT NULL AND (try_strptime(", datetimeSources, ", '", dateFormats,
      "') IS NULL OR regexp_matches(", columnQuoted, ", '[.,][0-9]{6}[0-9]*[1-9]'))"
    ),
    default = paste0(
      columnQuoted, " IS NOT NULL AND (TRY_CAST(replace(", columnQuoted, ", ',', '.') AS ",
      duckdbTypes, ") IS NULL OR regexp_matches(", columnQuoted, ", '[.,][0-9]{", dataScales,
      "}[0-9]*[1-9]'))"
    )
  )

  # Regra de cada apontamento: erro de codificacao no texto, conversao nos demais tipos
  findingRules <- fifelse(
    test = isTextColumn,
    yes = "ENCODING",
    no = "CONVERSION"
  )

  # Um apontamento por coluna, nulo quando a coluna esta conforme
  findingExpressions <- paste0(
    "CASE WHEN ", findingConditions, " THEN {'RULE': '", findingRules,
    "', 'COLUMN_NAME': '", sourceDataLayout$COLUMN_NAME, "', 'OBSERVED_VALUE': ",
    columnQuoted, ", 'CONSTRAINT_NAME': NULL::VARCHAR} END"
  )

  # Quantidade de campos diferente do layout, apontada na linha
  fieldCountFinding <- paste0(
    "CASE WHEN FIELD_COUNT <> ", length(columnQuoted),
    " THEN {'RULE': 'FIELD_COUNT', 'COLUMN_NAME': NULL::VARCHAR, ",
    "'OBSERVED_VALUE': CAST(FIELD_COUNT AS VARCHAR), 'CONSTRAINT_NAME': NULL::VARCHAR} END"
  )

  # Posicao da coluna DATA_REFERENCIA no layout; vazia quando o TXT nao a traz
  monthPosition <- which(sourceDataLayout$COLUMN_NAME == "DATA_REFERENCIA")

  # DATA_REFERENCIA convertida de cada linha do TXT
  monthSource <- paste0(
    "CAST(try_strptime(", columnQuoted[monthPosition], ", '", dateFormats[monthPosition],
    "') AS DATE)"
  )

  # DATA_REFERENCIA do TXT diferente do mes da carga, apontada na linha
  monthFinding <- paste0(
    "CASE WHEN ", monthSource, " <> DATE '", ingestManifest$DATA_REFERENCIA,
    "' THEN {'RULE': 'DATA_REFERENCIA', 'COLUMN_NAME': 'DATA_REFERENCIA', ",
    "'OBSERVED_VALUE': ", columnQuoted[monthPosition], ", 'CONSTRAINT_NAME': NULL::VARCHAR} END"
  )[length(monthPosition) > 0L]

  ## Acrescenta a data do mes no APPEND, quando o TXT nao a traz
  LoggerPipelineBlock("Acrescenta a data do mes no APPEND, quando o TXT nao a traz")

  # Tabela por mes de referencia sem a coluna DATA_REFERENCIA no TXT
  isMonthColumn <- (ingestManifest$LOAD_MODE == "APPEND") &&
    !("DATA_REFERENCIA" %in% sourceDataLayout$COLUMN_NAME)

  # Sem a data do mes, nenhuma coluna a acrescentar
  monthExpression <- character(0L)

  # Com a data do mes, coluna DATE com o mes da carga
  if(isMonthColumn){
    monthExpression <- paste0("DATE '", ingestManifest$DATA_REFERENCIA, "' AS DATA_REFERENCIA")
  }

  ## Carrega o TXT na tabela tipada do schema de trabalho
  LoggerPipelineBlock("Carrega o TXT na tabela tipada do schema de trabalho")

  # Recria a tabela: uma linha por linha fisica do TXT, numerada, com o registro bruto, as
  # colunas tipadas e os apontamentos; byte fora de UTF-8 interrompe a leitura
  tryCatch(
    expr = DuckdbExecuteTemplate(
      fileTemplate = "duckdb_create_TABLE_SOURCE.sql",
      tagsTemplate = list(
        tag_table_name = ingestManifest$TABLE_NAME,
        tag_txt_file_path = sourceDataFile$FILE_PATH,
        tag_line_delimiter = intToUtf8(31L),
        tag_field_delimiter = ";",
        tag_source_expressions = stri_flatten(
          str = sourceExpressions,
          collapse = ",\n    "
        ),
        tag_typed_expressions = stri_flatten(
          str = c(paste0(typedExpressions, " AS ", columnQuoted), monthExpression),
          collapse = ",\n  "
        ),
        tag_finding_expressions = stri_flatten(
          str = c(fieldCountFinding, monthFinding, findingExpressions),
          collapse = ",\n    "
        )
      )
    ),
    error = function(loadError){
      cli_abort(
        "Falha na carga do TXT {.file {sourceFileName}}, que deve estar em UTF-8.",
        parent = loadError
      )
    }
  )

  ## Confere a carga com a contagem independente do TXT e com o layout (R1)
  LoggerPipelineBlock("Confere a carga com a contagem independente do TXT e com o layout (R1)")

  # Linhas carregadas e numero da ultima linha na tabela
  sourceCount <- tbl(
    src = DuckdbConnection(),
    from = I(sourceTableName)
  ) |>
    summarise(
      N_ROWS = n(),
      N_LAST_LINE = coalesce(
        max(
          LINE_NUMBER,
          na.rm = TRUE
        ),
        0L
      )
    ) |>
    DbCollect()

  # Linhas carregadas na tabela
  rowCount <- as.integer64(sourceCount$N_ROWS)

  # Numero da ultima linha carregada
  lastLine <- as.integer64(sourceCount$N_LAST_LINE)

  # Linhas do TXT contadas pelo sistema operacional
  fileLineCount <- CountLinesTxt(sourceDataFile$FILE_PATH)

  # Interrompe quando o sistema operacional nao contou as linhas do TXT
  if(is.na(fileLineCount)){
    cli_abort(
      "Não foi possível contar as linhas do TXT {.path {sourceDataFile$FILE_PATH}} pelo wc."
    )
  }

  # TXT sem linhas
  isEmptyFile <- (rowCount == 0L)

  # Ultima linha carregada alem das linhas do TXT; linhas em branco ficam fora da tabela
  hasLineDifference <- (lastLine > fileLineCount)

  # Total de registros informado no rodape do layout
  recordCount <- sourceDataLayout$RECORD_COUNT[1L]

  # Linhas carregadas diferentes do total do layout
  hasRecordDifference <- (rowCount != recordCount)

  # Interrompe quando o TXT esta vazio ou a carga diverge do TXT ou do layout
  if(isEmptyFile || hasLineDifference || hasRecordDifference){
    cli_abort(paste(
      "R1: carregadas {rowCount} linhas, última {lastLine}, TXT com {fileLineCount} linhas,",
      "layout com {recordCount} registros."
    ))
  }

  ## Registra a carga no log do pipeline
  LoggerPipelineBlock(
    blockDescription = "Registra a carga no log do pipeline",
    SOURCE_FILE = sourceFileName,
    SOURCE_TABLE = sourceTableName,
    TOTAL_ROW_COUNT = rowCount,
    FILE_LINE_COUNT = fileLineCount,
    RECORD_COUNT = recordCount
  )

  ## Monta a tabela carregada: chave da carga, tabela tipada e linhas carregadas
  LoggerPipelineBlock("Monta a tabela carregada: chave da carga, tabela tipada e linhas carregadas")
  sourceTable <- tibble(
    TABLE_CODE = ingestManifest$TABLE_CODE,
    DATA_REFERENCIA = ingestManifest$DATA_REFERENCIA,
    TABLE_NAME = ingestManifest$TABLE_NAME,
    LOAD_MODE = ingestManifest$LOAD_MODE,
    ID_DI_INGEST_RUN = ingestManifest$ID_DI_INGEST_RUN,
    ID_DI_INGEST_MANIFEST = ingestManifest$ID_DI_INGEST_MANIFEST,
    SOURCE_TABLE = sourceTableName,
    TOTAL_ROW_COUNT = rowCount
  )

  # Retorna a chave da carga e a tabela tipada
  return(sourceTable)
}
####
## Fim
#
