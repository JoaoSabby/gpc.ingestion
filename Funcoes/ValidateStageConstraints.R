ValidateStageConstraints <- function(cleanStage, tableConstraints, ingestionContext){

  ## Reune as colunas do destino e os dados do evento

  # Colunas da tabela de destino, com tipo e familia
  oracleColumns <- tableConstraints$columns

  # Nomes das colunas da tabela de destino
  columnNames <- oracleColumns$COLUMN_NAME

  # Tabela de destino do evento
  tableName <- cleanStage$TABLE_NAME

  # Colunas presentes no layout do arquivo
  layoutColumns <- cleanStage$SOURCE_LAYOUT

  # Data do mes de referencia no formato ISO
  referenceDate <- as.character(as.Date(ingestionContext$DATA_REFERENCIA))

  ## Monta as expressoes da view tipada

  # Texto de origem: campo do layout, data do mes ou NULL
  sourceExpressions <- fcase(
    columnNames %in% layoutColumns, paste0('"', columnNames, '"'),
    columnNames == "DATA_REFERENCIA", paste0("'", referenceDate, "'"),
    default = "CAST(NULL AS VARCHAR)"
  )

  # Numero com virgula decimal convertido para o tipo do motor
  numberExpressions <- paste0(
    "TRY_CAST(replace(", sourceExpressions, ", ',', '.') AS ", oracleColumns$DUCKDB_TYPE, ")"
  )

  # BINARY_FLOAT passa por FLOAT para manter a precisao do Oracle
  floatExpressions <- paste0(
    "CAST(TRY_CAST(replace(", sourceExpressions, ", ',', '.') AS FLOAT) AS DOUBLE)"
  )

  # Data e hora nos formatos ISO, dd/mm/aaaa, dd/mm/aaaa hh:mm:ss e aaaammdd
  datetimeCoalesce <- paste0(
    "coalesce(TRY_CAST(", sourceExpressions, " AS TIMESTAMP), ",
    "try_strptime(", sourceExpressions, ", '%d/%m/%Y'), ",
    "try_strptime(", sourceExpressions, ", '%d/%m/%Y %H:%M:%S'), ",
    "try_strptime(", sourceExpressions, ", '%Y%m%d'))"
  )

  # DATE do Oracle nao guarda fracao de segundo
  datetimeExpressions <- fifelse(
    oracleColumns$DATA_TYPE == "DATE",
    paste0("date_trunc('second', ", datetimeCoalesce, ")"),
    datetimeCoalesce
  )

  # Valor tipado conforme a familia do tipo Oracle
  typedExpressions <- fcase(
    oracleColumns$TYPE_FAMILY == "TEXT", sourceExpressions,
    oracleColumns$DATA_TYPE == "BINARY_FLOAT", floatExpressions,
    oracleColumns$TYPE_FAMILY == "NUMBER", numberExpressions,
    default = datetimeExpressions
  )

  # Cada coluna com o texto de origem e o valor tipado
  columnExpressions <- paste0(
    sourceExpressions, ' AS "', columnNames, '__SOURCE", ',
    typedExpressions, ' AS "', columnNames, '"'
  )

  ## Cria a view tipada com o texto de origem e o valor tipado
  DuckdbExecute(
    TemplateRender(
      fileTemplate = "duckdb_create_TABLE_TYPED.sql",
      tagsTemplate = list(
        tag_table_name = tableName,
        tag_column_expressions = str_flatten(columnExpressions, collapse = ",\n  ")
      )
    )
  )

  ## Classifica as colunas para as regras

  # Colunas NOT NULL
  isRequired <- oracleColumns$NULLABLE == "N"

  # Colunas que passam por conversao de tipo
  isTyped <- oracleColumns$TYPE_FAMILY != "TEXT"

  # Colunas de texto com tamanho maximo
  isText <- oracleColumns$TYPE_FAMILY == "TEXT" & !is.na(oracleColumns$CHAR_LENGTH)

  # Tamanho em bytes (B) ou em caracteres (C), conforme a semantica da coluna
  lengthFunctions <- fifelse(oracleColumns$CHAR_USED %in% "B", "strlen", "length")

  # VARCHAR2 e CHAR com semantica de caractere em banco AL32UTF8
  hasByteLimit <- oracleColumns$CHAR_USED %in% "C" &
    oracleColumns$DATA_TYPE %in% c("VARCHAR2", "CHAR") &
    oracleColumns$CHARACTER_SET %in% "AL32UTF8"

  # Teto em bytes dessas colunas, onde o tamanho em UTF-8 do motor coincide com o do Oracle
  byteLimits <- fifelse(hasByteLimit, as.integer(oracleColumns$DATA_LENGTH), NA_integer_)

  # Colunas do layout que nao existem no destino
  extraColumns <- setdiff(layoutColumns, columnNames)

  # Layout traz a coluna DATA_REFERENCIA
  hasReferenceColumn <- "DATA_REFERENCIA" %in% intersect(columnNames, layoutColumns)

  ## Monta a condicao de violacao de tipo

  # Coluna de origem e coluna tipada entre aspas
  sourceColumns <- paste0('"', columnNames, '__SOURCE"')
  typedColumns <- paste0('"', columnNames, '"')

  # Divisor em microssegundos da precisao do TIMESTAMP; 1 para DATE e precisao 6
  hasFractionLimit <- oracleColumns$DATA_TYPE != "DATE" & oracleColumns$TIME_PRECISION %in% 0:5
  fractionDivisor <- fifelse(
    hasFractionLimit,
    as.character(as.integer(10^(6 - oracleColumns$TIME_PRECISION))),
    "1"
  )

  # TIMESTAMP com mais de seis digitos de fracao no texto de origem
  fractionExcess <- fifelse(
    oracleColumns$DATA_TYPE != "DATE",
    paste0(" OR regexp_matches(", sourceColumns, ", ':[0-9]{2}[.,][0-9]{6}0*[1-9]')"),
    ""
  )

  # Data e hora fora do intervalo do Oracle ou com fracao alem da precisao
  datetimeConditions <- paste0(
    sourceColumns, " IS NOT NULL AND (", typedColumns, " IS NULL OR CASE WHEN ", typedColumns,
    " BETWEEN TIMESTAMP '0001-01-01 00:00:00' AND TIMESTAMP '9999-12-31 23:59:59.999999'",
    " THEN epoch_us(", typedColumns, ") % ", fractionDivisor, " <> 0 ELSE TRUE END",
    fractionExcess, ")"
  )

  # Numero sem precisao declarada com escala acima do limite
  scaleConditions <- paste0(
    sourceColumns, " IS NOT NULL AND (", typedColumns, " IS NULL OR NOT regexp_full_match(",
    sourceColumns, ", '[+-]?[0-9]*([.,][0-9]{0,", oracleColumns$MAX_SCALE, "}0*)?'))"
  )

  # Valor preenchido que nao converte para o tipo
  castConditions <- paste0(sourceColumns, " IS NOT NULL AND ", typedColumns, " IS NULL")

  # Condicao de tipo conforme a familia
  typeConditions <- fcase(
    !is.na(oracleColumns$MAX_SCALE), scaleConditions,
    oracleColumns$TYPE_FAMILY == "DATETIME", datetimeConditions,
    default = castConditions
  )

  ## Monta a condicao de violacao de tamanho

  # Teto em bytes, quando existir
  byteConditions <- fifelse(
    is.na(byteLimits),
    "",
    paste0(" OR strlen(", sourceColumns, ") > ", byteLimits)
  )

  # Caracteres ou bytes acima do tamanho da coluna
  lengthConditions <- paste0(
    lengthFunctions, "(", sourceColumns, ") > ", as.integer(oracleColumns$CHAR_LENGTH),
    byteConditions
  )

  ## Monta a tabela de regras: nome, tipo, coluna, valor observado e condicao

  # CHECKs da tabela de destino
  checkTable <- tableConstraints$checks

  # Data de referencia do arquivo diferente do mes do evento
  referenceCondition <- paste0(
    "\"DATA_REFERENCIA\" IS NOT NULL AND \"DATA_REFERENCIA\" <> TIMESTAMP '",
    referenceDate, " 00:00:00'"
  )

  # Uma linha por regra
  ruleTable <- bind_rows(
    tibble(
      name = paste0("FC_", tableName),
      type = "FIELD_COUNT",
      column = "",
      observed = "FIELD_COUNT",
      condition = paste("FIELD_COUNT IS DISTINCT FROM", length(layoutColumns))
    ),
    tibble(
      name = paste0("NN_", tableName, "_", columnNames[isRequired], recycle0 = TRUE),
      type = "NOT_NULL",
      column = columnNames[isRequired],
      observed = "NULL",
      condition = paste(sourceColumns[isRequired], "IS NULL", recycle0 = TRUE)
    ),
    tibble(
      name = paste0("DT_", tableName, "_", columnNames[isTyped], recycle0 = TRUE),
      type = "DATA_TYPE",
      column = columnNames[isTyped],
      observed = sourceColumns[isTyped],
      condition = typeConditions[isTyped]
    ),
    tibble(
      name = paste0("ML_", tableName, "_", columnNames[isText], recycle0 = TRUE),
      type = "MAX_LENGTH",
      column = columnNames[isText],
      observed = sourceColumns[isText],
      condition = lengthConditions[isText]
    ),
    tibble(
      name = checkTable$CONSTRAINT_NAME,
      type = "CHECK",
      column = "",
      observed = "NULL",
      condition = paste0("NOT coalesce((", checkTable$SEARCH_CONDITION, "), TRUE)", recycle0 = TRUE)
    ),
    tibble(
      name = rep(paste0("DR_", tableName), hasReferenceColumn),
      type = "CHECK",
      column = "DATA_REFERENCIA",
      observed = '"DATA_REFERENCIA__SOURCE"',
      condition = referenceCondition
    ),
    tibble(
      name = paste0("EX_", tableName, "_", extraColumns, recycle0 = TRUE),
      type = "EXTRA_COLUMN",
      column = extraColumns,
      observed = "NULL",
      condition = "LINE_NUMBER = 1"
    )
  )

  # Coluna extra e aviso na linha 0; as demais regras sao erro na linha do arquivo
  isExtra <- ruleTable$type == "EXTRA_COLUMN"
  ruleTable$line <- fifelse(isExtra, "0", "LINE_NUMBER")
  ruleTable$severity <- fifelse(isExtra, "WARNING", "ERROR")

  ## Encurta nomes acima de 128 caracteres

  # CRC32 do nome completo, para que regras distintas nunca compartilhem o mesmo nome
  nameHashes <- map_chr(
    .x = ruleTable$name,
    .f = function(ruleName) digest(ruleName, algo = "crc32", serialize = FALSE)
  )

  # Nome encurtado com sufixo CRC32 quando passa do limite do Oracle
  ruleTable$name <- fifelse(
    nchar(ruleTable$name) > 128L,
    paste0(str_sub(ruleTable$name, 1L, 119L), "_", nameHashes),
    ruleTable$name
  )

  ## Grava todas as nao conformidades no qk em uma unica consulta

  # Selecao de cada regra
  ruleSelects <- pmap_chr(
    .l = ruleTable,
    .f = function(name, type, column, observed, condition, line, severity){
      TemplateRender(
        fileTemplate = "duckdb_select_TABLE_AUDIT_RULE.sql",
        tagsTemplate = list(
          tag_table_name = tableName,
          tag_line_number = line,
          tag_constraint_name = name,
          tag_constraint_type = type,
          tag_severity = severity,
          tag_column_name = column,
          tag_observed_value = observed,
          tag_violation_condition = condition
        )
      )
    }
  )

  # Tabela de auditoria com todas as regras unidas
  DuckdbExecute(
    TemplateRender(
      fileTemplate = "duckdb_create_TABLE_AUDIT.sql",
      tagsTemplate = list(
        tag_table_name = tableName,
        tag_rule_selects = str_flatten(ruleSelects, collapse = "\nUNION ALL\n")
      )
    )
  )

  ## Substitui a auditoria do evento no Oracle

  # Tag do evento
  eventTags <- list(tag_event_id = ingestionContext$ID_DI_LOAD_EVENT)

  # Remove a auditoria de uma execucao anterior do mesmo evento
  DuckdbOracleExecute(
    TemplateRender(
      fileTemplate = "oracle_delete_DI_LOAD_AUDIT.sql",
      tagsTemplate = eventTags
    )
  )

  # Grava a auditoria do evento
  DuckdbExecute(
    TemplateRender(
      fileTemplate = "duckdb_insert_DI_LOAD_AUDIT.sql",
      tagsTemplate = c(eventTags, list(tag_table_name = tableName))
    )
  )

  ## Conta as linhas rejeitadas: ao menos uma nao conformidade ERROR
  nRejected <- tbl(DuckdbConnection(), I(paste0("qk.main.", tableName, "_AUDIT"))) |>
    filter(SEVERITY == "ERROR", LINE_NUMBER > 0) |>
    summarise(N_REJECTED = n_distinct(LINE_NUMBER)) |>
    pull(N_REJECTED) |>
    as.numeric()

  ## Aponta o stage para a view tipada

  # View tipada no catalogo qk
  cleanStage$STAGE_TABLE <- paste0(tableName, "_TYPED")

  # Linhas rejeitadas, para o manifesto
  cleanStage$MANIFEST$REJECTED_ROW_COUNT <- nRejected

  # Retorna o stage validado
  return(cleanStage)
}
####
## Fim
#
