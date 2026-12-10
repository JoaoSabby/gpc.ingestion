ValidateStageConstraints <- function(cleanStage, tableConstraints, ingestionContext){

  ## Colunas do Oracle, nome da tabela e data do mes
  oracleColumns <- tableConstraints$columns
  columnNames <- oracleColumns$COLUMN_NAME
  tableName <- cleanStage$TABLE_NAME
  layoutColumns <- cleanStage$SOURCE_LAYOUT
  referenceDate <- format(ingestionContext$DATA_REFERENCIA)

  ## Texto de origem: campo do layout, data do mes ou NULL
  sourceExpressions <- ifelse(
    columnNames %in% layoutColumns, sprintf('"%s"', columnNames),
    ifelse(
      columnNames == "DATA_REFERENCIA", sprintf("'%s'", referenceDate), "CAST(NULL AS VARCHAR)"
    )
  )

  ## Valor tipado conforme a familia do tipo Oracle
  typedExpressions <- ifelse(
    oracleColumns$TYPE_FAMILY == "TEXT", sourceExpressions,
    ifelse(
      oracleColumns$TYPE_FAMILY == "NUMBER",
      ifelse(
        oracleColumns$DATA_TYPE == "BINARY_FLOAT",
        sprintf("CAST(TRY_CAST(replace(%s, ',', '.') AS FLOAT) AS DOUBLE)", sourceExpressions),
        sprintf(
          "TRY_CAST(replace(%s, ',', '.') AS %s)", sourceExpressions, oracleColumns$DUCKDB_TYPE
        )
      ),
      sprintf(paste0(
        ifelse(oracleColumns$DATA_TYPE == "DATE", "date_trunc('second', ", "("),
        "coalesce(TRY_CAST(%1$s AS TIMESTAMP), try_strptime(%1$s, '%%d/%%m/%%Y'), ",
        "try_strptime(%1$s, '%%d/%%m/%%Y %%H:%%M:%%S'), try_strptime(%1$s, '%%Y%%m%%d')))"
      ), sourceExpressions)
    )
  )

  ## Cria a view tipada com o texto de origem e o valor tipado
  DuckdbExecute(TemplateRender(
    fileTemplate = "duckdb_create_TABLE_TYPED.sql",
    tagsTemplate = list(
      tag_table_name = tableName,
      tag_column_expressions = paste(
        sprintf(
          '%s AS "%s__SOURCE", %s AS "%s"',
          sourceExpressions, columnNames, typedExpressions, columnNames
        ),
        collapse = ",\n  "
      )
    )
  ))

  ## Regras de coluna conforme o dicionario Oracle
  isRequired <- oracleColumns$NULLABLE == "N"
  isTyped <- oracleColumns$TYPE_FAMILY != "TEXT"
  isText <- oracleColumns$TYPE_FAMILY == "TEXT" & !is.na(oracleColumns$CHAR_LENGTH)
  lengthFunctions <- ifelse(oracleColumns$CHAR_USED %in% "B", "strlen", "length")
  ## Teto em bytes das colunas VARCHAR2 e CHAR com semantica de caractere em banco
  ## AL32UTF8, onde o tamanho em UTF-8 do DuckDB coincide com o do Oracle
  byteLimits <- ifelse(
    oracleColumns$CHAR_USED %in% "C" & oracleColumns$DATA_TYPE %in% c("VARCHAR2", "CHAR") &
      oracleColumns$CHARACTER_SET %in% "AL32UTF8",
    oracleColumns$DATA_LENGTH, NA
  )
  extraColumns <- setdiff(layoutColumns, columnNames)
  hasReferenceColumn <- "DATA_REFERENCIA" %in% intersect(columnNames, layoutColumns)

  ## Condicao de tipo: data e hora no intervalo e na precisao do Oracle, numero com escala
  datetimeConditions <- sprintf(
    paste0(
      '"%1$s__SOURCE" IS NOT NULL AND ("%1$s" IS NULL OR CASE WHEN "%1$s" BETWEEN ',
      'TIMESTAMP \'0001-01-01 00:00:00\' AND TIMESTAMP \'9999-12-31 23:59:59.999999\' ',
      'THEN epoch_us("%1$s") %% %2$s <> 0 ELSE TRUE END%3$s)'
    ),
    columnNames,
    ifelse(
      oracleColumns$DATA_TYPE != "DATE" & oracleColumns$TIME_PRECISION %in% 0:5,
      format(10^(6 - oracleColumns$TIME_PRECISION), scientific = FALSE), "1"
    ),
    ifelse(
      oracleColumns$DATA_TYPE != "DATE",
      sprintf(' OR regexp_matches("%s__SOURCE", \':[0-9]{2}[.,][0-9]{6}0*[1-9]\')', columnNames),
      ""
    )
  )
  scaleConditions <- sprintf(
    paste0(
      '"%1$s__SOURCE" IS NOT NULL AND ("%1$s" IS NULL OR ',
      'NOT regexp_full_match("%1$s__SOURCE", \'[+-]?[0-9]*([.,][0-9]{0,%2$d}0*)?\'))'
    ),
    columnNames, oracleColumns$MAX_SCALE
  )
  typeConditions <- ifelse(
    !is.na(oracleColumns$MAX_SCALE), scaleConditions,
    ifelse(
      oracleColumns$TYPE_FAMILY == "DATETIME", datetimeConditions,
      sprintf('"%1$s__SOURCE" IS NOT NULL AND "%1$s" IS NULL', columnNames)
    )
  )

  ## Condicao de tamanho: caracteres ou bytes, conforme a semantica da coluna
  lengthConditions <- paste0(
    sprintf(
      '%s("%s__SOURCE") > %d',
      lengthFunctions, columnNames, as.integer(oracleColumns$CHAR_LENGTH)
    ),
    ifelse(
      is.na(byteLimits), "",
      sprintf(' OR strlen("%s__SOURCE") > %d', columnNames, as.integer(byteLimits))
    )
  )

  ## Tabela de regras: nome, tipo, coluna, valor observado e condicao de violacao
  checkTable <- tableConstraints$checks
  referenceCondition <- sprintf(
    "\"DATA_REFERENCIA\" IS NOT NULL AND \"DATA_REFERENCIA\" <> TIMESTAMP '%s 00:00:00'",
    referenceDate
  )
  ruleTable <- rbind(
    data.frame(
      name = sprintf("FC_%s", tableName),
      type = "FIELD_COUNT",
      column = "",
      observed = "FIELD_COUNT",
      condition = sprintf("FIELD_COUNT IS DISTINCT FROM %d", length(layoutColumns))
    ),
    data.frame(
      name = sprintf("NN_%s_%s", tableName, columnNames[isRequired]),
      type = rep("NOT_NULL", sum(isRequired)),
      column = columnNames[isRequired],
      observed = rep("NULL", sum(isRequired)),
      condition = sprintf('"%s__SOURCE" IS NULL', columnNames[isRequired])
    ),
    data.frame(
      name = sprintf("DT_%s_%s", tableName, columnNames[isTyped]),
      type = rep("DATA_TYPE", sum(isTyped)),
      column = columnNames[isTyped],
      observed = sprintf('"%s__SOURCE"', columnNames[isTyped]),
      condition = typeConditions[isTyped]
    ),
    data.frame(
      name = sprintf("ML_%s_%s", tableName, columnNames[isText]),
      type = rep("MAX_LENGTH", sum(isText)),
      column = columnNames[isText],
      observed = sprintf('"%s__SOURCE"', columnNames[isText]),
      condition = lengthConditions[isText]
    ),
    data.frame(
      name = checkTable$CONSTRAINT_NAME,
      type = rep("CHECK", nrow(checkTable)),
      column = rep("", nrow(checkTable)),
      observed = rep("NULL", nrow(checkTable)),
      condition = sprintf("NOT coalesce((%s), TRUE)", checkTable$SEARCH_CONDITION)
    ),
    data.frame(
      name = rep(sprintf("DR_%s", tableName), hasReferenceColumn),
      type = rep("CHECK", hasReferenceColumn),
      column = rep("DATA_REFERENCIA", hasReferenceColumn),
      observed = rep('"DATA_REFERENCIA__SOURCE"', hasReferenceColumn),
      condition = rep(referenceCondition, hasReferenceColumn)
    ),
    data.frame(
      name = sprintf("EX_%s_%s", tableName, extraColumns),
      type = rep("EXTRA_COLUMN", length(extraColumns)),
      column = extraColumns,
      observed = rep("NULL", length(extraColumns)),
      condition = rep("LINE_NUMBER = 1", length(extraColumns))
    )
  )

  ## Coluna extra e aviso na linha 0; as demais regras sao erro na linha do arquivo
  isExtra <- ruleTable$type == "EXTRA_COLUMN"
  ruleTable$line <- ifelse(isExtra, "0", "LINE_NUMBER")
  ruleTable$severity <- ifelse(isExtra, "WARNING", "ERROR")

  ## Nomes acima de 128 caracteres sao encurtados com sufixo CRC32 do nome completo,
  ## para que regras distintas nunca compartilhem o mesmo CONSTRAINT_NAME
  ruleNames <- ifelse(
    nchar(ruleTable$name) > 128L,
    sprintf(
      "%s_%s", substr(ruleTable$name, 1L, 119L),
      vapply(ruleTable$name, digest, character(1), algo = "crc32", serialize = FALSE)
    ),
    ruleTable$name
  )

  ## Selecao de cada regra
  ruleSelects <- vapply(
    seq_len(nrow(ruleTable)),
    function(ruleIndex){
      TemplateRender(
        fileTemplate = "duckdb_select_TABLE_AUDIT_RULE.sql",
        tagsTemplate = list(
          tag_table_name = tableName,
          tag_line_number = ruleTable$line[[ruleIndex]],
          tag_constraint_name = ruleNames[[ruleIndex]],
          tag_constraint_type = ruleTable$type[[ruleIndex]],
          tag_severity = ruleTable$severity[[ruleIndex]],
          tag_column_name = ruleTable$column[[ruleIndex]],
          tag_observed_value = ruleTable$observed[[ruleIndex]],
          tag_violation_condition = ruleTable$condition[[ruleIndex]]
        )
      )
    },
    character(1)
  )

  ## Grava todas as nao conformidades no dk em uma unica consulta
  DuckdbExecute(TemplateRender(
    fileTemplate = "duckdb_create_TABLE_AUDIT.sql",
    tagsTemplate = list(
      tag_table_name = tableName,
      tag_rule_selects = paste(ruleSelects, collapse = "\nUNION ALL\n")
    )
  ))

  ## Substitui a auditoria do evento no Oracle
  eventTags <- list(tag_event_id = ingestionContext$ID_DI_LOAD_EVENT)
  DuckdbOracleExecute(TemplateRender(
    fileTemplate = "oracle_delete_DI_LOAD_AUDIT.sql", tagsTemplate = eventTags
  ))
  DuckdbExecute(TemplateRender(
    fileTemplate = "duckdb_insert_DI_LOAD_AUDIT.sql",
    tagsTemplate = c(eventTags, list(tag_table_name = tableName))
  ))

  ## Linhas rejeitadas: ao menos uma nao conformidade ERROR
  nRejected <- as.numeric(DuckdbGetQuery(TemplateRender(
    fileTemplate = "duckdb_select_TABLE_AUDIT_COUNT.sql",
    tagsTemplate = list(tag_table_name = tableName)
  ))$N_REJECTED)

  ## Mesmo stage, agora apontando para a view tipada
  cleanStage$STAGE_TABLE <- sprintf("%s_TYPED", tableName)
  cleanStage$MANIFEST$REJECTED_ROW_COUNT <- nRejected
  cleanStage
}
####
## Fim
#
