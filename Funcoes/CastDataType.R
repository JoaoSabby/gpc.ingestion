#' @title Converter as colunas lidas nos tipos da carga
#'
#' @usage
#' CastDataType(sourceData, columnMapping)
#'
#' @description
#' Nó da fase Staging. Cria a tabela tipada `dk.INGESTION.<TABELA>_TYPE`, a única tabela
#' com os tipos da carga, a partir da tabela de leitura e do mapeamento das colunas.
#'
#' @details
#' Só entram as linhas com a quantidade de campos do layout. Conversão por tipo do motor:
#'
#' - **Texto tratado** (`IS_TEXT_CLEANSED`, colunas `VARCHAR2` e `CHAR` do Oracle sem
#'   annotation `HASH`), nesta ordem: `NA`, vazio e `""` viram nulo; U+FFFD vira espaço;
#'   acentuados ficam sem acento e `¹²³` vira `123`; maiúsculas; caracteres fora da lista
#'   aprovada (A-Z, 0-9, espaço e `. , - / ( ) & ' : ; % + _ * ! @ # $ = < > [ ] { } | \`)
#'   viram espaço; espaços repetidos viram um e as pontas são aparadas. Não há outro
#'   tratamento de controle nem de vazio.
#' - **Outro texto** (coluna `HASH`): como lido.
#' - **DECIMAL**: sem os espaços das pontas (o TXT traz espaço antes do número) e com a
#'   vírgula decimal trocada por ponto; vazio é nulo.
#' - **DATE** e **TIMESTAMP**: pelo `FORMATO` do layout; a fração de segundo é cortada em
#'   seis dígitos.
#'
#' O valor que não converte fica nulo e é apontado pela \code{\link{DetectDataFinding}}. No
#' APPEND, quando o TXT não traz `DATA_REFERENCIA`, a coluna entra com o mês da carga. A
#' tabela é materializada, e não uma view, para que as etapas seguintes não refaçam a
#' conversão.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(CastDataType, code = FALSE), "CastDataType")`
#'
#' @param sourceData `tibble` devolvido por \code{\link{LoadSourceData}}.
#' @param columnMapping `tibble` devolvido por \code{\link{ComposeColumnMapping}}.
#'
#' @return `sourceData` acrescido de `TYPE_ROW_COUNT` (`integer64`, linhas tipadas).
#'
#' @seealso \code{\link{LoadSourceData}}, \code{\link{DetectDataFinding}},
#'   \code{\link{CopyTableStageOracle}}
#'
#' @references
#' DuckDB Foundation. Text Functions (strip_accents, translate, regexp_replace).
#' \url{https://duckdb.org/docs/stable/sql/functions/text}
#'
#' ISO/IEC 8859-1:1998. Information technology: 8-bit single-byte coded graphic character
#' sets, Part 1: Latin alphabet No. 1.
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' dataType <- CastDataType(
#'   sourceData = sourceData,
#'   columnMapping = columnMapping
#' )
#' }
#'
#' @export
CastDataType <- function(sourceData, columnMapping){

  ## Monta a referencia de cada coluna lida e o valor sem espacos nas pontas
  LoggerPipelineBlock("Monta a referencia de cada coluna lida e o valor sem espacos nas pontas")

  # Coluna lida entre aspas
  columnQuoted <- paste0('"', columnMapping$COLUMN_NAME, '"')

  # Valor de numero e data sem espacos nas pontas; vazio vira nulo para nao ser apontado como erro de conversao
  trimmedSources <- paste0(
    "nullif(trim(",
    columnQuoted,
    "), '')"
  )

  ## Monta o tratamento de texto aprovado, na ordem: nulos, U+FFFD, acentos, maiusculas, caracteres fora da lista, espacos
  LoggerPipelineBlock("Monta o tratamento de texto aprovado, na ordem: nulos, U+FFFD, acentos, maiusculas, caracteres fora da lista, espacos")
  textExpressions <- paste0(
    "CASE WHEN ",
    columnQuoted,
    r"( IN ('NA', '', '""') THEN NULL ELSE trim(regexp_replace(regexp_replace(upper(translate(strip_accents(replace()",
    columnQuoted,
    r"(, chr(65533), ' ')), chr(185) || chr(178) || chr(179), '123')), '[^A-Z0-9 .,/()&'':;%+_*!@#$=<>\[\]{}|\\-]', ' ', 'g'), ' +', ' ', 'g')) END)"
  )

  ## Monta o valor tipado de cada coluna pelo tipo do motor
  LoggerPipelineBlock("Monta o valor tipado de cada coluna pelo tipo do motor")

  # Data e hora com a fracao de segundo cortada em seis digitos (microssegundos)
  datetimeSources <- paste0(
    "regexp_replace(",
    trimmedSources,
    r"(, '([.,][0-9]{6})[0-9]+', '\1'))"
  )

  # Tipo do motor de cada coluna
  duckdbTypes <- columnMapping$DUCKDB_TYPE

  # Formato da data no layout, no padrao do strptime
  dateFormats <- columnMapping$TXT_FORMAT

  # Texto tratado so nas colunas marcadas; texto da coluna HASH como lido; numero com virgula ou ponto decimal; data e data e hora pelo FORMATO do layout
  typedExpressions <- fcase(
    columnMapping$IS_TEXT_CLEANSED,
    textExpressions,
    duckdbTypes == "VARCHAR",
    columnQuoted,
    duckdbTypes == "DATE",
    paste0("CAST(try_strptime(", trimmedSources, ", '", dateFormats, "') AS DATE)"),
    duckdbTypes == "TIMESTAMP",
    paste0("try_strptime(", datetimeSources, ", '", dateFormats, "')"),
    default = paste0("TRY_CAST(replace(", trimmedSources, ", ',', '.') AS ", duckdbTypes, ")")
  )

  # Valor tipado com o nome da coluna
  typedExpressions <- paste0(typedExpressions, " AS ", columnQuoted)

  ## Acrescenta a data do mes no APPEND, quando o TXT nao a traz
  LoggerPipelineBlock("Acrescenta a data do mes no APPEND, quando o TXT nao a traz")

  # Tabela por mes de referencia sem a coluna DATA_REFERENCIA no TXT
  isMonthColumn <- (sourceData$LOAD_MODE == "APPEND") &&
    !("DATA_REFERENCIA" %in% columnMapping$COLUMN_NAME)

  # Coluna DATE com o mes da carga
  if(isMonthColumn){
    typedExpressions <- c(
      typedExpressions,
      paste0("DATE '", sourceData$DATA_REFERENCIA, "' AS DATA_REFERENCIA")
    )
  }

  ## Cria a tabela tipada com as linhas que tem a quantidade de campos do layout
  LoggerPipelineBlock("Cria a tabela tipada com as linhas que tem a quantidade de campos do layout")
  DuckdbExecuteTemplate(
    fileTemplate = "duckdb_create_TABLE_DATA_TYPE.sql",
    quackCatalog = "dk",
    tagsTemplate = list(
      tag_table_name = sourceData$TABLE_NAME,
      tag_field_count = nrow(columnMapping),
      tag_typed_expressions = stri_flatten(
        str = typedExpressions,
        collapse = ",\n  "
      )
    )
  )

  ## Conta as linhas tipadas
  LoggerPipelineBlock("Conta as linhas tipadas")
  typeRowCount <- tbl(
    src = DuckdbConnection(),
    from = I(paste0("dk.INGESTION.", sourceData$TABLE_NAME, "_TYPE"))
  ) |>
    count() |>
    DbPull("n") |>
    as.integer64()

  ## Registra a tipagem no log do pipeline
  LoggerPipelineBlock(
    blockDescription = "Registra a tipagem no log do pipeline",
    TYPE_ROW_COUNT = as.character(typeRowCount)
  )

  ## Monta a tipagem: leitura e linhas tipadas
  LoggerPipelineBlock("Monta a tipagem: leitura e linhas tipadas")
  dataType <- sourceData |>
    mutate(TYPE_ROW_COUNT = typeRowCount)

  # Retorna a tipagem
  return(dataType)
}
####
## Fim
#
