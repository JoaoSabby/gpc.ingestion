#' @title Inserir a _STAGE validada na tabela oficial do Oracle
#'
#' @usage
#' InsertTableOracle(auditTable, tableStructure)
#'
#' @description
#' Move as linhas válidas da tabela \code{_STAGE} para a tabela oficial do Oracle em
#' uma única transação, por \code{APPEND} na partição do mês ou por \code{MERGE} na
#' partição única \code{P_ALL}, com limite de rejeição e DML Error Logging.
#'
#' @details
#' A partição de destino é \code{FOR (DATE '<DATA_REFERENCIA>')} no \code{APPEND} e
#' \code{P_ALL} no \code{MERGE}. O limite \code{max_rejected_pct} vem da configuração
#' (vazio equivale a 100\%) e é comparado, dentro do bloco PL/SQL, com o percentual
#' rejeitado \eqn{100 \cdot R / T}, em que \eqn{R} são as linhas rejeitadas e \eqn{T}
#' as lidas. A tabela de erros segue o nome padrão do \code{DBMS_ERRLOG}
#' (\code{ERR$_<TABELA>}, com até 25 caracteres do nome). No \code{MERGE}, a chave é o
#' índice \code{UNIQUE} da tabela e só as linhas com alguma coluna diferente
#' (comparação por \code{DECODE}, que trata nulos como iguais) são atualizadas; tabela
#' \code{MERGE} sem índice \code{UNIQUE} interrompe a carga. Os templates são
#' \code{oracle_append_TABLE_FROM_STAGE.sql} e
#' \code{oracle_merge_TABLE_FROM_STAGE.sql}, executados por
#' \code{DuckdbOracleExecuteTemplate()}.
#'
#' @section Flow Chart:
#' `r flow_embed(flow_view(InsertTableOracle, code = FALSE), "InsertTableOracle")`
#'
#' @param auditTable \code{tibble} devolvido por \code{\link{PublishAudit}}, com a
#'   chave da carga, \code{LOAD_MODE}, o manifesto e as contagens \code{TOTAL_ROW_COUNT},
#'   \code{VALID_ROW_COUNT} e \code{REJECTED_ROW_COUNT}.
#' @param tableStructure \code{tibble} devolvido por
#'   \code{\link{ReadTableStructureOracle}}, com as colunas e a chave única da tabela
#'   oficial.
#'
#' @return \code{tibble} de uma linha com a chave da carga, \code{LOAD_MODE}, o
#'   manifesto, \code{VALID_ROW_COUNT} e as colunas da partição de destino
#'   (\code{PARTITION_ALTER}, \code{PARTITION_QUERY} e \code{PARTITION_NAME}).
#'
#' @seealso \code{\link{PublishAudit}}, \code{\link{SealTableOracle}},
#'   \code{\link{ReconcileTableOracle}}
#'
#' @references
#' Oracle (2024). Database SQL Language Reference 19c: INSERT (error_logging_clause) e
#' MERGE. \url{https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/}
#'
#' Oracle (2024). Database PL/SQL Packages and Types Reference 19c: DBMS_ERRLOG.
#' \url{https://docs.oracle.com/en/database/oracle/oracle-database/19/arpls/DBMS_ERRLOG.html}
#'
#' @author
#' {{< include /authors/authors.qmd >}}
#'
#' @examples
#' \dontrun{
#' insertedTable <- InsertTableOracle(
#'   auditTable = auditTable,
#'   tableStructure = tableStructure
#' )
#' }
#'
#' @export
InsertTableOracle <- function(auditTable, tableStructure){

  ## Define a particao de destino: a do mes no APPEND e a unica P_ALL no MERGE
  LoggerPipelineBlock("Define a particao de destino: a do mes no APPEND e a unica P_ALL no MERGE")

  # Carga por mes de referencia
  isAppend <- (auditTable$LOAD_MODE == "APPEND")

  # Particao de destino: a do mes no APPEND e a unica P_ALL no MERGE
  insertedTable <- auditTable |>
    select(TABLE_CODE, DATA_REFERENCIA, TABLE_NAME, LOAD_MODE, ID_DI_INGEST_RUN,
      ID_DI_INGEST_MANIFEST, VALID_ROW_COUNT) |>
    mutate(
      PARTITION_ALTER = fifelse(
        isAppend,
        paste0("FOR (DATE '", DATA_REFERENCIA, "')"),
        "P_ALL"
      ),
      PARTITION_QUERY = fifelse(
        isAppend,
        paste0("PARTITION FOR (DATE '", DATA_REFERENCIA, "')"),
        "PARTITION (P_ALL)"
      ),
      PARTITION_NAME = fifelse(
        isAppend,
        paste0(
          "P_", TABLE_NAME, "_DATA_REFERENCIA_",
          stri_replace_all_fixed(DATA_REFERENCIA, "-", "")
        ),
        "P_ALL"
      )
    )

  ## Define o limite de linhas rejeitadas e o percentual da entrega
  LoggerPipelineBlock("Define o limite de linhas rejeitadas e o percentual da entrega")

  # Limite do config.yaml; vazio desliga a regra, o que equivale a aceitar 100%
  maxRejectedPct <- fcoalesce(ConfigGet("max_rejected_pct") %||% NA_real_, 100)

  # Percentual de linhas rejeitadas com duas casas, para a mensagem
  rejectedPct <- round(
    x = 100 * as.numeric(auditTable$REJECTED_ROW_COUNT) / as.numeric(auditTable$TOTAL_ROW_COUNT),
    digits = 2L
  )

  ## Monta as listas de colunas da carga
  LoggerPipelineBlock("Monta as listas de colunas da carga")

  # Colunas da tabela oficial entre aspas, na ordem do Oracle
  columnQuoted <- paste0('"', tableStructure$COLUMNS[[1L]]$COLUMN_NAME, '"')

  # Tabela de erros do DML Error Logging, com o nome padrao do DBMS_ERRLOG
  errorTable <- paste0("ERR$_", str_sub(auditTable$TABLE_NAME, 1L, 25L))

  # Tags comuns ao APPEND e ao MERGE
  insertTags <- list(
    tag_table_name = auditTable$TABLE_NAME,
    tag_data_referencia = auditTable$DATA_REFERENCIA,
    tag_ingest_run_id = auditTable$ID_DI_INGEST_RUN,
    tag_manifest_id = auditTable$ID_DI_INGEST_MANIFEST,
    tag_total_row_count = auditTable$TOTAL_ROW_COUNT,
    tag_valid_row_count = auditTable$VALID_ROW_COUNT,
    tag_rejected_row_count = auditTable$REJECTED_ROW_COUNT,
    tag_rejected_pct = rejectedPct,
    tag_max_rejected_pct = maxRejectedPct,
    tag_partition_name = insertedTable$PARTITION_NAME,
    tag_error_table = errorTable,
    tag_column_names = stri_flatten(columnQuoted, collapse = ", ")
  )

  ## APPEND: insere as linhas da _STAGE em uma unica transacao, com limite, ERR$ e manifesto
  LoggerPipelineBlock(
    "APPEND: insere as linhas da _STAGE em uma unica transacao, com limite, ERR$ e manifesto"
  )
  if(isAppend){
    DuckdbOracleExecuteTemplate(
      fileTemplate = "oracle_append_TABLE_FROM_STAGE.sql",
      tagsTemplate = insertTags
    )
  }

  ## MERGE: atualiza as linhas que mudaram e insere as novas pela chave unica da tabela
  LoggerPipelineBlock(
    "MERGE: atualiza as linhas que mudaram e insere as novas pela chave unica da tabela"
  )

  # Colunas da chave unica da tabela
  uniqueKey <- tableStructure$UNIQUE_KEY[[1L]]

  # MERGE sem chave unica, que nao tem como casar as linhas
  isMergeWithoutKey <- !isAppend && (length(uniqueKey) == 0L)

  # Interrompe quando a tabela MERGE nao tem chave unica
  if(isMergeWithoutKey){
    cli_abort("Tabela MERGE {.val BDQ.{auditTable$TABLE_NAME}} sem índice UNIQUE.")
  }

  # Colunas fora da chave, as unicas atualizadas
  updateColumns <- setdiff(tableStructure$COLUMNS[[1L]]$COLUMN_NAME, uniqueKey)

  # Atualizacao so quando algum campo difere; DECODE trata nulo igual a nulo
  mergeUpdate <- ""

  # Com colunas fora da chave, monta o WHEN MATCHED
  if(length(updateColumns) > 0L){
    mergeUpdate <- paste0(
      "WHEN MATCHED THEN UPDATE SET ",
      stri_flatten(paste0('t."', updateColumns, '" = s."', updateColumns, '"'), collapse = ", "),
      " WHERE ",
      stri_flatten(
        paste0('DECODE(t."', updateColumns, '", s."', updateColumns, '", 0, 1) = 1'),
        collapse = " OR "
      )
    )
  }

  # Executa o MERGE em uma unica transacao, com limite, ERR$ e manifesto
  if(!isAppend){
    DuckdbOracleExecuteTemplate(
      fileTemplate = "oracle_merge_TABLE_FROM_STAGE.sql",
      tagsTemplate = c(
        insertTags,
        list(
          tag_merge_condition = stri_flatten(
            paste0('t."', uniqueKey, '" = s."', uniqueKey, '"'),
            collapse = " AND "
          ),
          tag_merge_update = mergeUpdate,
          tag_merge_values = stri_flatten(paste0("s.", columnQuoted), collapse = ", ")
        )
      )
    )
  }

  ## Registra a carga no log do pipeline
  LoggerPipelineBlock(
    blockDescription = "Registra a carga no log do pipeline",
    TABLE_NAME = auditTable$TABLE_NAME,
    LOAD_MODE = auditTable$LOAD_MODE,
    PARTITION_NAME = insertedTable$PARTITION_NAME
  )

  # Retorna a carga: chave da carga, manifesto e particao de destino
  return(insertedTable)
}
####
## Fim
#
