ReadTableConstraintsOracle <- function(){

  ## Le a tabela do mes gravada pela IngestCurrent
  ingestionTable <- ConfigGet("ingestion_table")

  ## Le do dicionario do Oracle a estrutura da tabela de destino

  # Tabela de destino
  tableName <- ingestionTable$TABLE_NAME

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

  # Particionamento, subparticionamento e compressao
  oraclePartitioning <- DuckdbOracleQuery(
    TemplateRender(
      fileTemplate = "oracle_select_TABLE_PARTITIONING.sql",
      tagsTemplate = tableTags
    )
  )

  ## Confere a existencia e o particionamento conforme o modo de carga

  # Interrompe quando a tabela nao tem colunas no dicionario
  if(nrow(oracleColumns) == 0L){
    cli_abort("Tabela {.val BDQ.{tableName}} sem colunas no dicionário (inexistente?).")
  }

  # Interrompe quando a tabela nao e particionada
  if(nrow(oraclePartitioning) != 1L){
    cli_abort("Tabela {.val BDQ.{tableName}} não particionada.")
  }

  # Particao range por DATA_REFERENCIA
  isRangeByReference <- identical(oraclePartitioning$PARTITIONING_TYPE, "RANGE") &&
    identical(oraclePartitioning$PARTITION_KEY, "DATA_REFERENCIA")

  # Particao interval, que cria a particao do mes na carga
  hasInterval <- !is.na(oraclePartitioning$INTERVAL)

  # Tabela pronta para o modo APPEND
  isAppendReady <- isRangeByReference && hasInterval

  # Tabela com uma unica particao
  hasSinglePartition <- as.numeric(oraclePartitioning$PARTITION_COUNT) == 1

  # Particao unica chamada P_ALL
  hasPartitionAll <- as.numeric(oraclePartitioning$N_PARTITION_ALL) == 1

  # Tabela pronta para o modo UPSERT
  isUpsertReady <- hasSinglePartition && hasPartitionAll

  # Modo de carga da tabela
  loadMode <- ingestionTable$LOAD_MODE

  # Tabela em carga por mes
  isAppend <- identical(loadMode, "APPEND")

  # Tabela em carga total
  isUpsert <- identical(loadMode, "UPSERT")

  # Interrompe quando a tabela APPEND nao tem particao interval por DATA_REFERENCIA
  if(isAppend && !isAppendReady){
    cli_abort("Tabela APPEND {.val BDQ.{tableName}} sem partição interval por DATA_REFERENCIA.")
  }

  # Interrompe quando a tabela UPSERT nao tem a particao unica P_ALL
  if(isUpsert && !isUpsertReady){
    cli_abort("Tabela UPSERT {.val BDQ.{tableName}} deve ter uma única partição P_ALL.")
  }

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

  # Coluna com tipo coberto pela tabela de conversao
  isSupported <- isText | isDecimal | isInteger | isUnbounded | isDouble | isDatetime

  # Colunas com tipo fora da tabela de conversao
  unsupportedColumns <- oracleColumns$COLUMN_NAME[!isSupported]

  # Interrompe quando ha coluna com tipo nao suportado
  if(length(unsupportedColumns) > 0L){
    cli_abort("Colunas com tipo não suportado na carga: {.val {unsupportedColumns}}.")
  }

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
  tableConstraints <- list(
    columns = oracleColumns,
    checks = oracleChecks,
    keys = oracleKeys,
    batch_key = batchKey
  )

  # Retorna colunas, CHECKs, chaves e chave do lote
  return(tableConstraints)
}
####
## Fim
#
