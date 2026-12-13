ReadTableConstraintsOracle <- function(targetTable){

  ## Le do dicionario do Oracle a estrutura da tabela de destino

  # Tabela de destino conferida na Verification
  tableName <- targetTable$TABLE_NAME

  # Tag comum as consultas do dicionario
  tableTags <- list(tag_table_name = tableName)

  # Colunas reais da tabela, com tipo, tamanho e nulidade
  oracleColumns <- DuckdbOracleQuery(
    TemplateRender(
      fileTemplate = "oracle_select_TABLE_COLUMNS.sql",
      tagsTemplate = tableTags
    )
  )

  # CHECKs habilitados, sem os de nulidade simples
  oracleChecks <- DuckdbOracleQuery(
    TemplateRender(
      fileTemplate = "oracle_select_TABLE_CHECKS.sql",
      tagsTemplate = tableTags
    )
  )

  # Colunas das chaves primaria e unicas
  oracleKeys <- DuckdbOracleQuery(
    TemplateRender(
      fileTemplate = "oracle_select_TABLE_KEYS.sql",
      tagsTemplate = tableTags
    )
  )

  ## Classifica cada coluna Oracle numa familia de tipo

  # Tipo de cada coluna
  dataType <- oracleColumns$DATA_TYPE

  # Precisao de cada coluna
  dataPrecision <- oracleColumns$DATA_PRECISION

  # Escala de cada coluna
  dataScale <- oracleColumns$DATA_SCALE

  # Escala ausente equivale a zero
  numberScale <- fcoalesce(as.numeric(dataScale), 0)

  # Texto
  isText <- dataType %in% c("VARCHAR2", "NVARCHAR2", "CHAR", "NCHAR")

  # NUMBER com precisao e escala dentro da precisao
  isDecimal <- dataType == "NUMBER" & !is.na(dataPrecision) &
    numberScale >= 0 & numberScale <= dataPrecision

  # NUMBER inteiro sem precisao declarada
  isInteger <- dataType == "NUMBER" & is.na(dataPrecision) & !is.na(dataScale) & dataScale == 0

  # FLOAT(126) ou NUMBER sem precisao nem escala
  isUnbounded <- (dataType == "FLOAT" & dataPrecision %in% 126) |
    (dataType == "NUMBER" & is.na(dataPrecision) & is.na(dataScale))

  # Ponto flutuante binario
  isDouble <- dataType %in% c("BINARY_FLOAT", "BINARY_DOUBLE")

  # DATE ou TIMESTAMP sem fuso horario
  isDatetime <- dataType == "DATE" |
    (str_starts(dataType, "TIMESTAMP") & !str_detect(dataType, fixed("TIME ZONE")))

  ## Monta o tipo do motor de processamento e a familia de cada coluna

  # DECIMAL com precisao limitada a 38, o maximo do motor
  decimalType <- glue("DECIMAL({pmin(as.integer(dataPrecision), 38L)},{as.integer(numberScale)})")

  # Tipo do motor de processamento
  oracleColumns$DUCKDB_TYPE <- fcase(
    isText, "VARCHAR",
    isDecimal, as.character(decimalType),
    isInteger, "DECIMAL(38,0)",
    isUnbounded, "DECIMAL(38,10)",
    isDouble, "DOUBLE",
    default = "TIMESTAMP"
  )

  # Familia do tipo, usada na conversao e nas regras
  oracleColumns$TYPE_FAMILY <- fcase(
    isText, "TEXT",
    isDatetime, "DATETIME",
    default = "NUMBER"
  )

  # Escala maxima aceita nos numeros sem precisao declarada
  oracleColumns$MAX_SCALE <- fifelse(isUnbounded, 10L, NA_integer_)

  # Digitos de fracao de segundo do TIMESTAMP(n); DATE nao tem fracao
  timestampPrecision <- as.integer(str_match(dataType, "^TIMESTAMP\\(([0-9])\\)$")[, 2L])

  # Precisao de tempo de cada coluna
  oracleColumns$TIME_PRECISION <- fifelse(dataType == "DATE", 0L, timestampPrecision)

  ## Define a chave do lote

  # Colunas da chave primaria
  primaryKey <- oracleKeys$COLUMN_NAME[oracleKeys$CONSTRAINT_TYPE == "P"]

  # Linhas das constraints UNIQUE com prefixo NK_ (chave natural)
  isNaturalKey <- oracleKeys$CONSTRAINT_TYPE == "U" &
    str_starts(oracleKeys$CONSTRAINT_NAME, "NK_")

  # Nome da primeira chave natural
  naturalKeyName <- head(oracleKeys$CONSTRAINT_NAME[isNaturalKey], 1L)

  # Linhas das colunas da chave natural
  isNaturalKeyColumn <- isNaturalKey & oracleKeys$CONSTRAINT_NAME %in% naturalKeyName

  # Colunas da chave natural
  naturalKey <- oracleKeys$COLUMN_NAME[isNaturalKeyColumn]

  # PK de uma unica coluna ID_, que e surrogate
  isSurrogateKey <- length(primaryKey) == 1L && str_starts(primaryKey, "ID_")

  # Chave do lote padrao: a PK
  batchKey <- primaryKey

  # Tabela com chave natural declarada
  hasNaturalKey <- length(naturalKey) > 0L

  # Chave natural no lugar da PK surrogate
  if(isSurrogateKey && hasNaturalKey){
    batchKey <- naturalKey
  }

  ## Reune a estrutura da tabela de destino
  tableConstraints <- tibble(
    COLUMNS   = list(oracleColumns),
    CHECKS    = list(oracleChecks),
    KEYS      = list(oracleKeys),
    BATCH_KEY = list(batchKey)
  )

  # Retorna colunas, CHECKs, chaves e chave do lote
  return(tableConstraints)
}
####
## Fim
#
