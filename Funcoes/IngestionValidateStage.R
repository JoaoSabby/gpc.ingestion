#' @title Validar o stage contra as regras da tabela Oracle
#'
#' @usage
#' IngestionValidateStage(run, tableInfo, layoutColumns, tableConstraints, cleanRows)
#'
#' @description
#' Passo `VALIDATE_STAGE` (fase Transformation, etapa Conforming). Converte o stage
#' higienizado para os tipos do Oracle, aplica as regras de qualidade, grava as não
#' conformidades em `dk.main.<TABELA>_AUDIT` e em `DI_LOAD_AUDIT` e conta as linhas
#' rejeitadas.
#'
#' @param run Lista devolvida por `IngestionStartRun()`.
#' @param tableInfo Lista com `TABLE_CODE`, `TABLE_NAME`, `BATCH_NUM` e `LOAD_MODE`.
#' @param layoutColumns Vetor de caracteres com os nomes das colunas do layout.
#' @param tableConstraints Lista devolvida por `IngestionReadConstraints()` em `value`.
#' @param cleanRows Número de linhas higienizadas; liga este passo ao anterior.
#'
#' @details
#' **Conversão.** A view `<TABELA>_TYPED` traz cada coluna do Oracle como texto de
#' origem (`"COLUNA__SOURCE"`) e como valor tipado (`"COLUNA"`). Números aceitam vírgula
#' decimal, sem separador de milhar. Datas aceitam `AAAA-MM-DD` (com ou sem hora),
#' `DD/MM/AAAA` (com ou sem hora) e `AAAAMMDD`. Colunas do Oracle ausentes do layout
#' entram como `NULL`, exceto `DATA_REFERENCIA`, que recebe a data do mês. Em destino `DATE`, a
#' fração de segundo é descartada já na conversão, como no Oracle, para que a chave
#' primária e os CHECKs sejam avaliados sobre o valor que de fato será gravado.
#' Em destino `BINARY_FLOAT`, o número passa pela precisão de 32 bits (`FLOAT`) antes
#' de voltar a `DOUBLE`, pelo mesmo motivo.
#'
#' **Regras** (severidade `ERROR`, exceto quando indicado):
#'
#' | Código | Tipo | Viola quando |
#' | --- | --- | --- |
#' | `FC_<T>` | `FIELD_COUNT` | a linha não tem a quantidade de campos do layout |
#' | `NN_<T>_<C>` | `NOT_NULL` | coluna obrigatória vazia |
#' | `DT_<T>_<C>` | `DATA_TYPE` | texto preenchido que não converte para o tipo, mais de 10 casas decimais em `NUMBER` sem precisão ou `FLOAT`, data fora dos anos 0001 a 9999 (inclusive `infinity`), ou fração de segundo além da precisão de `TIMESTAMP(p)` ou além de 6 casas, limite do DuckDB |
#' | `ML_<T>_<C>` | `MAX_LENGTH` | texto maior que o tamanho da coluna; com semântica de caractere em banco `AL32UTF8`, também acima do limite em bytes (`DATA_LENGTH`) |
#' | nome da constraint | `CHECK` | a condição CHECK do Oracle é falsa |
#' | `DR_<T>` | `CHECK` | `DATA_REFERENCIA` do arquivo diferente do mês (dia 1, 00:00:00) |
#' | nome da PK | `PRIMARY_KEY` | a chave repete uma linha anterior |
#' | `EX_<T>_<C>` | `EXTRA_COLUMN` (`WARNING`) | coluna do layout ausente no Oracle |
#'
#' A condição CHECK do Oracle é avaliada no DuckDB sobre os valores tipados; uma
#' condição com sintaxe exclusiva do Oracle faz o passo falhar com a mensagem do DuckDB.
#' O tamanho usa bytes (`strlen`) quando a coluna Oracle é medida em bytes e caracteres
#' (`length`) quando é medida em caracteres.
#'
#' **Gravação.** As regras são unidas em uma única consulta. A auditoria anterior do
#' manifesto é apagada antes da cópia para `DI_LOAD_AUDIT`, o que permite repetir o
#' passo.
#'
#' @section Fluxo lógico:
#' 1. Monta e cria a view tipada.
#' 1. Monta a tabela de regras e a seleção de cada regra.
#' 1. Grava `<TABELA>_AUDIT` com todas as regras.
#' 1. Substitui a auditoria do manifesto em `DI_LOAD_AUDIT`.
#' 1. Conta as linhas rejeitadas.
#'
#' @section Estrutura da função:
#' `r flow_embed(
#'   flow_view(IngestionValidateStage, prefix = "#", code = FALSE, narrow = TRUE),
#'   "IngestionValidateStage_fluxo"
#' )`
#'
#' @section Funções chamadas:
#' `r flow_embed(
#'   flow_view_deps(
#'     IngestionValidateStage, max_depth = 2, show_imports = "packages", lines = FALSE
#'   ),
#'   "IngestionValidateStage_dependencias"
#' )`
#'
#' @returns Lista com `value` (número de linhas rejeitadas) e `manifest`
#'   (`REJECTED_ROW_COUNT` e as contagens seguintes como `NULL`).
#'
#' @examples
#' \dontrun{
#' IngestionValidateStage(run, tableInfo, c("COD", "NOME"), tableConstraints, 1000)
#' }
#'
#' @seealso \code{\link{IngestionReadConstraints}}, \code{\link{IngestionConformTable}}
#'
#' @references
#' ISO/IEC 25012:2008. Software engineering: Data quality model.
#'
#' ISO 9000:2015. Quality management systems: Fundamentals and vocabulary
#' (não conformidade).
#'
#' DuckDB. Casting e funções de data.
#' \url{https://duckdb.org/docs/stable/sql/expressions/cast}
#'
#' @importFrom cli cli_abort
#' @importFrom digest digest
#' @export
IngestionValidateStage <- function(run, tableInfo, layoutColumns, tableConstraints, cleanRows) {

  # Colunas do Oracle, nome da tabela e data do mes
  oracleColumns <- tableConstraints$columns
  columnNames <- oracleColumns$COLUMN_NAME
  tableName <- tableInfo$TABLE_NAME
  referenceDate <- format(run$data_referencia)

  # Texto de origem: campo do layout, data do mes ou NULL
  sourceExpressions <- ifelse(
    columnNames %in% layoutColumns, sprintf('"%s"', columnNames),
    ifelse(columnNames == "DATA_REFERENCIA", sprintf("'%s'", referenceDate), "CAST(NULL AS VARCHAR)")
  )

  # Valor tipado conforme a familia do tipo Oracle
  typedExpressions <- ifelse(
    oracleColumns$TYPE_FAMILY == "TEXT", sourceExpressions,
    ifelse(
      oracleColumns$TYPE_FAMILY == "NUMBER",
      ifelse(
        oracleColumns$DATA_TYPE == "BINARY_FLOAT",
        sprintf("CAST(TRY_CAST(replace(%s, ',', '.') AS FLOAT) AS DOUBLE)", sourceExpressions),
        sprintf("TRY_CAST(replace(%s, ',', '.') AS %s)", sourceExpressions, oracleColumns$DUCKDB_TYPE)
      ),
      sprintf(paste0(
        ifelse(oracleColumns$DATA_TYPE == "DATE", "date_trunc('second', ", "("),
        "coalesce(TRY_CAST(%1$s AS TIMESTAMP), try_strptime(%1$s, '%%d/%%m/%%Y'), ",
        "try_strptime(%1$s, '%%d/%%m/%%Y %%H:%%M:%%S'), try_strptime(%1$s, '%%Y%%m%%d')))"
      ), sourceExpressions)
    )
  )

  # Cria a view tipada com o texto de origem e o valor tipado
  DuckdbExecute(TemplateRender(
    fileTemplate = "duckdb_create_TABLE_TYPED.sql.template",
    tagsTemplate = list(
      tag_table_name = tableName,
      tag_column_expressions = paste(
        sprintf('%s AS "%s__SOURCE", %s AS "%s"', sourceExpressions, columnNames, typedExpressions, columnNames),
        collapse = ",\n  "
      )
    )
  ))

  # Regras de coluna conforme o dicionario Oracle
  isRequired <- oracleColumns$NULLABLE == "N"
  isTyped <- oracleColumns$TYPE_FAMILY != "TEXT"
  isText <- oracleColumns$TYPE_FAMILY == "TEXT" & !is.na(oracleColumns$CHAR_LENGTH)
  lengthFunctions <- ifelse(oracleColumns$CHAR_USED %in% "B", "strlen", "length")
  # Teto em bytes das colunas VARCHAR2 e CHAR com semantica de caractere em banco
  # AL32UTF8, onde o tamanho em UTF-8 do DuckDB coincide com o do Oracle
  byteLimits <- ifelse(
    oracleColumns$CHAR_USED %in% "C" & oracleColumns$DATA_TYPE %in% c("VARCHAR2", "CHAR") &
      oracleColumns$CHARACTER_SET %in% "AL32UTF8",
    oracleColumns$DATA_LENGTH, NA
  )
  extraColumns <- setdiff(layoutColumns, columnNames)
  hasReferenceColumn <- "DATA_REFERENCIA" %in% intersect(columnNames, layoutColumns)

  # Tabela de regras: uma linha por regra, nas colunas das tags do template
  ruleTable <- rbind(
    data.frame(
      line = "LINE_NUMBER", name = sprintf("FC_%s", tableName), type = "FIELD_COUNT", severity = "ERROR",
      column = "", observed = "FIELD_COUNT",
      condition = sprintf("FIELD_COUNT IS DISTINCT FROM %d", length(layoutColumns))
    ),
    data.frame(
      line = rep("LINE_NUMBER", sum(isRequired)), name = sprintf("NN_%s_%s", tableName, columnNames[isRequired]),
      type = rep("NOT_NULL", sum(isRequired)), severity = rep("ERROR", sum(isRequired)),
      column = columnNames[isRequired], observed = rep("NULL", sum(isRequired)),
      condition = sprintf('"%s__SOURCE" IS NULL', columnNames[isRequired])
    ),
    data.frame(
      line = rep("LINE_NUMBER", sum(isTyped)), name = sprintf("DT_%s_%s", tableName, columnNames[isTyped]),
      type = rep("DATA_TYPE", sum(isTyped)), severity = rep("ERROR", sum(isTyped)),
      column = columnNames[isTyped], observed = sprintf('"%s__SOURCE"', columnNames[isTyped]),
      condition = ifelse(
        is.na(oracleColumns$MAX_SCALE[isTyped]),
        ifelse(
          oracleColumns$TYPE_FAMILY[isTyped] == "DATETIME",
          sprintf(
            paste0('"%1$s__SOURCE" IS NOT NULL AND ("%1$s" IS NULL OR CASE WHEN "%1$s" BETWEEN ',
              'TIMESTAMP \'0001-01-01 00:00:00\' AND TIMESTAMP \'9999-12-31 23:59:59.999999\' ',
              'THEN epoch_us("%1$s") %% %2$s <> 0 ELSE TRUE END%3$s)'),
            columnNames[isTyped],
            ifelse(
              oracleColumns$DATA_TYPE[isTyped] != "DATE" & oracleColumns$TIME_PRECISION[isTyped] %in% 0:5,
              format(10^(6 - oracleColumns$TIME_PRECISION[isTyped]), scientific = FALSE), "1"
            ),
            ifelse(
              oracleColumns$DATA_TYPE[isTyped] != "DATE",
              sprintf(' OR regexp_matches("%s__SOURCE", \':[0-9]{2}[.,][0-9]{6}0*[1-9]\')', columnNames[isTyped]),
              ""
            )
          ),
          sprintf('"%1$s__SOURCE" IS NOT NULL AND "%1$s" IS NULL', columnNames[isTyped])
        ),
        sprintf(
          paste0('"%1$s__SOURCE" IS NOT NULL AND ("%1$s" IS NULL OR ',
            'NOT regexp_full_match("%1$s__SOURCE", \'[+-]?[0-9]*([.,][0-9]{0,%2$d}0*)?\'))'),
          columnNames[isTyped], oracleColumns$MAX_SCALE[isTyped]
        )
      )
    ),
    data.frame(
      line = rep("LINE_NUMBER", sum(isText)), name = sprintf("ML_%s_%s", tableName, columnNames[isText]),
      type = rep("MAX_LENGTH", sum(isText)), severity = rep("ERROR", sum(isText)),
      column = columnNames[isText], observed = sprintf('"%s__SOURCE"', columnNames[isText]),
      condition = paste0(
        sprintf('%s("%s__SOURCE") > %d', lengthFunctions[isText], columnNames[isText],
                as.integer(oracleColumns$CHAR_LENGTH[isText])),
        ifelse(
          is.na(byteLimits[isText]), "",
          sprintf(' OR strlen("%s__SOURCE") > %d', columnNames[isText], as.integer(byteLimits[isText]))
        )
      )
    ),
    data.frame(
      line = rep("LINE_NUMBER", nrow(tableConstraints$checks)), name = tableConstraints$checks$CONSTRAINT_NAME,
      type = rep("CHECK", nrow(tableConstraints$checks)), severity = rep("ERROR", nrow(tableConstraints$checks)),
      column = rep("", nrow(tableConstraints$checks)), observed = rep("NULL", nrow(tableConstraints$checks)),
      condition = sprintf("NOT coalesce((%s), TRUE)", tableConstraints$checks$SEARCH_CONDITION)
    ),
    data.frame(
      line = rep("LINE_NUMBER", hasReferenceColumn), name = rep(sprintf("DR_%s", tableName), hasReferenceColumn),
      type = rep("CHECK", hasReferenceColumn), severity = rep("ERROR", hasReferenceColumn),
      column = rep("DATA_REFERENCIA", hasReferenceColumn), observed = rep('"DATA_REFERENCIA__SOURCE"', hasReferenceColumn),
      condition = rep(sprintf(
        "\"DATA_REFERENCIA\" IS NOT NULL AND \"DATA_REFERENCIA\" <> TIMESTAMP '%s 00:00:00'", referenceDate
      ), hasReferenceColumn)
    ),
    data.frame(
      line = rep("0", length(extraColumns)), name = sprintf("EX_%s_%s", tableName, extraColumns),
      type = rep("EXTRA_COLUMN", length(extraColumns)), severity = rep("WARNING", length(extraColumns)),
      column = extraColumns, observed = rep("NULL", length(extraColumns)),
      condition = rep("LINE_NUMBER = 1", length(extraColumns))
    )
  )

  # Nomes acima de 128 caracteres sao encurtados com sufixo CRC32 do nome completo,
  # para que regras distintas nunca compartilhem o mesmo CONSTRAINT_NAME
  ruleNames <- ifelse(
    nchar(ruleTable$name) > 128L,
    sprintf(
      "%s_%s", substr(ruleTable$name, 1L, 119L),
      vapply(ruleTable$name, digest::digest, character(1), algo = "crc32", serialize = FALSE)
    ),
    ruleTable$name
  )

  # Selecao de cada regra
  ruleSelects <- vapply(
    seq_len(nrow(ruleTable)),
    function(ruleIndex) {
      TemplateRender(
        fileTemplate = "duckdb_select_TABLE_AUDIT_RULE.sql.template",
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

  # Selecao das duplicatas de chave primaria
  primaryKeyColumns <- sprintf('"%s"', tableConstraints$primary_key)
  primaryKeySelect <- TemplateRender(
    fileTemplate = "duckdb_select_TABLE_AUDIT_PRIMARY_KEY.sql.template",
    tagsTemplate = list(
      tag_table_name = tableName,
      tag_constraint_name = tableConstraints$primary_key_name,
      tag_primary_key_columns = paste(primaryKeyColumns, collapse = ", "),
      tag_primary_key_not_null = paste(sprintf("%s IS NOT NULL", primaryKeyColumns), collapse = " AND ")
    )
  )

  # Grava todas as nao conformidades no dk em uma unica consulta
  DuckdbExecute(TemplateRender(
    fileTemplate = "duckdb_create_TABLE_AUDIT.sql.template",
    tagsTemplate = list(
      tag_table_name = tableName,
      tag_rule_selects = paste(c(ruleSelects, primaryKeySelect), collapse = "\nUNION ALL\n")
    )
  ))

  # Substitui a auditoria do manifesto no Oracle
  manifestId <- DuckdbGetQuery(TemplateRender(
    fileTemplate = "duckdb_select_DI_LOAD_MANIFEST_ID.sql.template",
    tagsTemplate = list(tag_run_id = run$id, tag_table_code = tableInfo$TABLE_CODE)
  ))$ID_DI_LOAD_MANIFEST
  if (length(manifestId) != 1L) {
    cli::cli_abort("Manifesto da tabela {.val {tableInfo$TABLE_CODE}} não encontrado na execução.")
  }
  DuckdbOracleExecute(TemplateRender(
    fileTemplate = "oracle_delete_DI_LOAD_AUDIT.sql.template",
    tagsTemplate = list(tag_manifest_id = manifestId)
  ))
  DuckdbExecute(TemplateRender(
    fileTemplate = "duckdb_insert_DI_LOAD_AUDIT.sql.template",
    tagsTemplate = list(tag_table_name = tableName, tag_manifest_id = manifestId)
  ))

  # Linhas rejeitadas: ao menos uma nao conformidade ERROR
  nRejected <- as.numeric(DuckdbGetQuery(TemplateRender(
    fileTemplate = "duckdb_select_TABLE_AUDIT_COUNT.sql.template",
    tagsTemplate = list(tag_table_name = tableName)
  ))$N_REJECTED)

  list(
    value = nRejected,
    manifest = list(
      REJECTED_ROW_COUNT = nRejected,
      VALID_ROW_COUNT = NA,
      INSERTED_ROW_COUNT = NA,
      EXISTING_ROW_COUNT = NA
    )
  )
}
####
## Fim
#
