ReadTableConstraintsOracle <- function(ingestionContext){

  ## Colunas, CHECKs, chaves e particionamento da tabela de destino
  tableName <- ingestionContext$TABLE_NAME
  tableTags <- list(tag_table_name = tableName)
  oracleColumns <- DuckdbOracleQuery(TemplateRender(
    fileTemplate = "oracle_select_TABLE_COLUMNS.sql", tagsTemplate = tableTags
  ))
  oracleChecks <- DuckdbOracleQuery(TemplateRender(
    fileTemplate = "oracle_select_TABLE_CHECKS.sql", tagsTemplate = tableTags
  ))
  oracleKeys <- DuckdbOracleQuery(TemplateRender(
    fileTemplate = "oracle_select_TABLE_KEYS.sql", tagsTemplate = tableTags
  ))
  oraclePartitioning <- DuckdbOracleQuery(TemplateRender(
    fileTemplate = "oracle_select_TABLE_PARTITIONING.sql", tagsTemplate = tableTags
  ))

  ## A tabela precisa existir e ser particionada conforme o modo de carga
  if(nrow(oracleColumns) == 0L){
    cli_abort("Tabela {.val BDQ.{tableName}} sem colunas no dicionario (inexistente?).")
  }
  if(nrow(oraclePartitioning) != 1L){
    cli_abort("Tabela {.val BDQ.{tableName}} nao particionada.")
  }
  isAppendReady <- identical(oraclePartitioning$PARTITIONING_TYPE, "RANGE") &&
    identical(oraclePartitioning$PARTITION_KEY, "DATA_REFERENCIA") &&
    !is.na(oraclePartitioning$INTERVAL)
  isUpsertReady <- as.numeric(oraclePartitioning$PARTITION_COUNT) == 1 &&
    as.numeric(oraclePartitioning$N_PARTITION_ALL) == 1
  if(identical(ingestionContext$LOAD_MODE, "APPEND") && !isAppendReady){
    cli_abort(
      "Tabela APPEND {.val BDQ.{tableName}} deve ter particao interval por DATA_REFERENCIA."
    )
  }
  if(identical(ingestionContext$LOAD_MODE, "UPSERT") && !isUpsertReady){
    cli_abort("Tabela UPSERT {.val BDQ.{tableName}} deve ter uma unica particao P_ALL.")
  }
  if(!oraclePartitioning$SUBPARTITIONING_TYPE %in% c("NONE", "HASH")){
    cli_abort(
      "Subparticao {.val {oraclePartitioning$SUBPARTITIONING_TYPE}} nao suportada na carga."
    )
  }

  ## Tipo do motor de processamento e familia de cada coluna Oracle
  isText <- oracleColumns$DATA_TYPE %in% c("VARCHAR2", "NVARCHAR2", "CHAR", "NCHAR")
  numberScale <- ifelse(is.na(oracleColumns$DATA_SCALE), 0, oracleColumns$DATA_SCALE)
  isDecimal <- oracleColumns$DATA_TYPE == "NUMBER" & !is.na(oracleColumns$DATA_PRECISION) &
    numberScale >= 0 & numberScale <= oracleColumns$DATA_PRECISION
  isInteger <- oracleColumns$DATA_TYPE == "NUMBER" & is.na(oracleColumns$DATA_PRECISION) &
    !is.na(oracleColumns$DATA_SCALE) & oracleColumns$DATA_SCALE == 0
  isUnbounded <- (oracleColumns$DATA_TYPE == "FLOAT" & oracleColumns$DATA_PRECISION %in% 126) |
    (oracleColumns$DATA_TYPE == "NUMBER" & is.na(oracleColumns$DATA_PRECISION) &
    is.na(oracleColumns$DATA_SCALE))
  isDouble <- oracleColumns$DATA_TYPE %in% c("BINARY_FLOAT", "BINARY_DOUBLE")
  isDatetime <- oracleColumns$DATA_TYPE == "DATE" |
    (startsWith(oracleColumns$DATA_TYPE, "TIMESTAMP") &
    !grepl("TIME ZONE", oracleColumns$DATA_TYPE, fixed = TRUE))

  ## Tipos fora da tabela de conversao interrompem a tabela
  isSupported <- isText | isDecimal | isInteger | isUnbounded | isDouble | isDatetime
  if(!all(isSupported)){
    unsupportedColumns <- oracleColumns$COLUMN_NAME[!isSupported]
    cli_abort("Colunas com tipo nao suportado na carga: {.val {unsupportedColumns}}.")
  }

  ## Monta tipo e familia de forma vetorizada
  oracleColumns$DUCKDB_TYPE <- ifelse(
    isText, "VARCHAR",
    ifelse(isDecimal,
      sprintf(
        "DECIMAL(%d,%d)",
        pmin(as.integer(oracleColumns$DATA_PRECISION), 38L), as.integer(numberScale)
      ),
      ifelse(
        isInteger, "DECIMAL(38,0)",
        ifelse(isUnbounded, "DECIMAL(38,10)", ifelse(isDouble, "DOUBLE", "TIMESTAMP"))
      )
    )
  )
  oracleColumns$TYPE_FAMILY <- ifelse(isText, "TEXT", ifelse(isDatetime, "DATETIME", "NUMBER"))
  oracleColumns$MAX_SCALE <- ifelse(isUnbounded, 10L, NA_integer_)
  oracleColumns$TIME_PRECISION <- ifelse(
    oracleColumns$DATA_TYPE == "DATE", 0L,
    suppressWarnings(as.integer(sub("^TIMESTAMP\\(([0-9])\\)$", "\\1", oracleColumns$DATA_TYPE)))
  )

  ## Chave do lote: a UNIQUE NK_ quando a PK e uma unica coluna ID_; senao, a PK
  primaryKey <- oracleKeys$COLUMN_NAME[oracleKeys$CONSTRAINT_TYPE == "P"]
  isNaturalKey <- oracleKeys$CONSTRAINT_TYPE == "U" & startsWith(oracleKeys$CONSTRAINT_NAME, "NK_")
  naturalKeyName <- head(oracleKeys$CONSTRAINT_NAME[isNaturalKey], 1L)
  isNaturalKeyColumn <- isNaturalKey & oracleKeys$CONSTRAINT_NAME %in% naturalKeyName
  naturalKey <- oracleKeys$COLUMN_NAME[isNaturalKeyColumn]
  useNaturalKey <- length(primaryKey) == 1L && startsWith(primaryKey, "ID_") &&
    length(naturalKey) > 0L
  batchKey <- if(useNaturalKey) naturalKey else primaryKey

  ## Clausula de armazenamento da _LOAD: compressao e subparticao da tabela final
  compressFor <- oraclePartitioning$DEF_COMPRESS_FOR
  compressClause <- if(isTRUE(compressFor %in% c("ADVANCED", "BASIC"))){
    sprintf("ROW STORE COMPRESS %s", compressFor)
  } else {
    "NOCOMPRESS"
  }
  hashClause <- if(identical(oraclePartitioning$SUBPARTITIONING_TYPE, "HASH")){
    sprintf(
      "PARTITION BY HASH (%s) PARTITIONS %d",
      oraclePartitioning$SUBPARTITION_KEY, as.integer(oraclePartitioning$DEF_SUBPARTITION_COUNT)
    )
  } else {
    ""
  }

  list(
    columns = oracleColumns,
    checks = oracleChecks,
    keys = oracleKeys,
    batch_key = batchKey,
    storage_clause = trimws(paste(compressClause, hashClause))
  )
}
####
## Fim
#
