#' @title Cenários do teste integrado
#'
#' @description
#' Executa os cenários do roteiro de teste e as verificações automáticas, chamados pelo
#' `executar_teste.R` com `max_rejected_pct` 100.
#'
#' @details
#' 1. Mês 2026-09 com quatro tabelas, todas concluídas.
#' 1. Mês 2026-10 com coluna nova na `TST_CONTA`, que reprova a carga (`EXTRA_COLUMN`) e
#'     mantém os ZIPs na entrada.
#' 1. ZIP corrigido sem a coluna nova: só a `TST_CONTA` é processada e as demais tabelas
#'     são puladas pelo manifesto.
#' 1. Mês 2026-11 com quatro tabelas, todas concluídas.
#' 1. Execução sem ZIP na entrada, que devolve `FALSE`.
#'
#' Nos cenários 1 a 4, `CheckVoilaProgress()` confere que o Voilà acompanhou o pipeline de
#' cada tabela processada até o estado final esperado.
#'
#' Ao fim, as verificações conferem no Oracle execuções, manifestos, fases, _STAGE
#' removidas, partições seladas e linhas carregadas de cada tabela; falha em uma
#' verificação interrompe o roteiro.
#'
#' @references
#' Nenhuma referência verificável identificada.
#'
#' @md
#'
#' @author
#' {{< include /authors/authors.qmd >}}

# Cenarios do roteiro de teste, executados por executar_teste.R com max_rejected_pct 100

message("\n#### 1. IngestCurrent: mes 2026-09, quatro tabelas")
resultSeptember <- IngestCurrent()
print(resultSeptember)
stopifnot(all(resultSeptember$LOAD_STATUS == "COMPLETE"), nrow(resultSeptember) == 4L)
CheckVoilaProgress(c(tstv01 = "done", tstv02 = "done", tstv03 = "done", tstv04 = "done"))

message("\n#### 2. IngestCurrent: mes 2026-10, TST_CONTA com coluna nova reprova a carga")
columnError <- RunExpectedError("IngestCurrent com coluna nova", IngestCurrent())
stopifnot(grepl("tstv01: .*EXTRA_COLUMN", conditionMessage(columnError)))
stopifnot(length(list.files("/soft/bdq/data/Entrada/extratoresantigos")) == 4L)
CheckVoilaProgress(c(tstv01 = "error", tstv02 = "done", tstv03 = "done", tstv04 = "done"))

message("\n#### 3. ZIP corrigido sem a coluna nova; so a TST_CONTA e processada")
contaLines10 <- c("abc;A;11;20250115", "2;Z;21;", "3;A;5;20250101")
bordaLines10 <- c(bordaLines, "12;7;;;;")
WriteTestZip(
  zipPath  = "/soft/bdq/data/Entrada/extratoresantigos/bdqv01_20261001.zip",
  zipFiles = list(
    tstv01_20261001.txt = contaLines10,
    tstv01_20261001_layout.txt = ComposeTestLayout(layoutConta, contaLines10, "20261001"),
    tstv03_20261001.txt = bordaLines10,
    tstv03_20261001_layout.txt = ComposeTestLayout(layoutBorda, bordaLines10, "20261001")
  )
)
resultOctober <- IngestCurrent()
print(resultOctober)
stopifnot(
  resultOctober$LOAD_STATUS[resultOctober$TABLE_CODE == "tstv01"] == "COMPLETE",
  all(resultOctober$LOAD_STATUS[resultOctober$TABLE_CODE != "tstv01"] == "SKIPPED")
)
CheckVoilaProgress(c(tstv01 = "done"))

message("\n#### 4. IngestCurrent: mes 2026-11, quatro tabelas")
resultNovember <- IngestCurrent()
print(resultNovember)
stopifnot(all(resultNovember$LOAD_STATUS == "COMPLETE"), nrow(resultNovember) == 4L)
CheckVoilaProgress(c(tstv01 = "done", tstv02 = "done", tstv03 = "done", tstv04 = "done"))

message("\n#### 5. IngestCurrent sem ZIP na entrada")
stopifnot(isFALSE(IngestCurrent()))

message("\n#### 6. Conferencia no Oracle")
ShowOracle("DI_INGEST_RUN", paste(
  "SELECT ID_DI_INGEST_RUN, SOURCE_KIND, RUN_REASON FROM BDQ.DI_INGEST_RUN",
  "ORDER BY ID_DI_INGEST_RUN"
))
ShowOracle("DI_INGEST_MANIFEST", paste(
  "SELECT SUBSTR(ID_DI_INGEST_RUN, 1, 13) AS EXECUCAO, TABLE_CODE,",
  "TO_CHAR(DATA_REFERENCIA, 'YYYY-MM') AS MES, INGEST_PHASE AS FASE,",
  "SUBSTR(FILE_SHA256, 1, 12) AS FILE_SHA256,",
  "SUBSTR(ID_DI_INGEST_MANIFEST_ORIGINAL, 1, 13) AS ORIGINAL,",
  "TOTAL_ROW_COUNT AS LIDAS, VALID_ROW_COUNT AS VALIDAS, REJECTED_ROW_COUNT AS REJEITADAS,",
  "LOADED_ROW_COUNT AS CARREGADAS FROM BDQ.DI_INGEST_MANIFEST ORDER BY ID_DI_INGEST_MANIFEST"
))
ShowOracle("Particoes", paste(
  "SELECT TABLE_NAME, PARTITION_NAME, READ_ONLY, NUM_ROWS FROM USER_TAB_PARTITIONS",
  "WHERE TABLE_NAME LIKE 'TST_%' ORDER BY TABLE_NAME, PARTITION_POSITION"
))
ShowOracle("Linhas por mes na TST_CONTA", paste(
  "SELECT TO_CHAR(DATA_REFERENCIA, 'YYYY-MM') AS MES, COUNT(*) AS LINHAS FROM BDQ.TST_CONTA",
  "GROUP BY DATA_REFERENCIA ORDER BY 1"
))
ShowOracle("Linhas nas tabelas MERGE", paste(
  "SELECT 'TST_CANAL' AS TABELA, COUNT(*) AS LINHAS FROM BDQ.TST_CANAL UNION ALL",
  "SELECT 'TST_BORDA', COUNT(*) FROM BDQ.TST_BORDA"
))
ShowOracle("Auditoria por manifesto", paste(
  "SELECT m.TABLE_CODE, TO_CHAR(m.DATA_REFERENCIA, 'YYYY-MM') AS MES, COUNT(*) AS LINHAS",
  "FROM BDQ.DI_INGEST_AUDIT a JOIN BDQ.DI_INGEST_MANIFEST m",
  "ON m.ID_DI_INGEST_RUN = a.ID_DI_INGEST_RUN",
  "AND m.ID_DI_INGEST_MANIFEST = a.ID_DI_INGEST_MANIFEST",
  "GROUP BY m.TABLE_CODE, m.DATA_REFERENCIA, m.ID_DI_INGEST_MANIFEST",
  "ORDER BY m.ID_DI_INGEST_MANIFEST"
))
ShowOracle("Apontamentos da TST_MOVIMENTO", paste(
  "SELECT a.LINE_NUMBER, JSON_SERIALIZE(a.AUDIT_CONTENT RETURNING VARCHAR2(4000)) AS CONTEUDO",
  "FROM BDQ.DI_INGEST_AUDIT a JOIN BDQ.DI_INGEST_MANIFEST m",
  "ON m.ID_DI_INGEST_RUN = a.ID_DI_INGEST_RUN",
  "AND m.ID_DI_INGEST_MANIFEST = a.ID_DI_INGEST_MANIFEST",
  "WHERE m.TABLE_CODE = 'tstv04' AND m.DATA_REFERENCIA = DATE '2026-09-01'",
  "ORDER BY a.LINE_NUMBER"
))
ShowOracle("Perfil por manifesto", paste(
  "SELECT m.TABLE_CODE, TO_CHAR(m.DATA_REFERENCIA, 'YYYY-MM') AS MES, COUNT(*) AS COLUNAS,",
  "MAX(p.ROW_COUNT) AS LINHAS FROM BDQ.DQ_PROFILE_COLUMN p JOIN BDQ.DI_INGEST_MANIFEST m",
  "ON m.ID_DI_INGEST_RUN = p.ID_DI_INGEST_RUN",
  "AND m.ID_DI_INGEST_MANIFEST = p.ID_DI_INGEST_MANIFEST",
  "GROUP BY m.TABLE_CODE, m.DATA_REFERENCIA, m.ID_DI_INGEST_MANIFEST",
  "ORDER BY m.ID_DI_INGEST_MANIFEST"
))

# Verificacoes automaticas do roteiro
checkCounts <- DuckdbOracleQuery(paste(
  "SELECT",
  "(SELECT COUNT(*) FROM BDQ.DI_INGEST_RUN) AS N_RUN,",
  "(SELECT COUNT(*) FROM BDQ.DI_INGEST_MANIFEST) AS N_MANIFEST,",
  "(SELECT COUNT(*) FROM BDQ.DI_INGEST_MANIFEST WHERE INGEST_PHASE = 'CONCLUDED')",
  "  AS N_CONCLUDED,",
  "(SELECT COUNT(*) FROM BDQ.DI_INGEST_AUDIT) AS N_AUDIT,",
  "(SELECT COUNT(*) FROM USER_TABLES WHERE TABLE_NAME LIKE '%\\_STAGE' ESCAPE '\\'",
  "  AND TABLE_NAME <> 'DI_EXCEPTION_STAGE') AS N_STAGE,",
  "(SELECT COUNT(*) FROM USER_TAB_PARTITIONS WHERE TABLE_NAME LIKE 'TST_%'",
  "  AND PARTITION_NAME NOT LIKE '%LEGACY' AND READ_ONLY <> 'YES') AS N_OPEN,",
  "(SELECT COUNT(*) FROM BDQ.TST_CONTA WHERE DATA_REFERENCIA = DATE '2026-09-01') AS N_CONTA_09,",
  "(SELECT COUNT(*) FROM BDQ.TST_CONTA WHERE DATA_REFERENCIA = DATE '2026-10-01') AS N_CONTA_10,",
  "(SELECT COUNT(*) FROM BDQ.TST_CONTA WHERE DATA_REFERENCIA = DATE '2026-11-01') AS N_CONTA_11,",
  "(SELECT COUNT(*) FROM BDQ.TST_MOVIMENTO) AS N_MOVIMENTO,",
  "(SELECT COUNT(*) FROM BDQ.TST_CANAL) AS N_CANAL,",
  "(SELECT COUNT(*) FROM BDQ.DI_INGEST_MANIFEST m WHERE m.INGEST_PHASE = 'CONCLUDED'",
  "  AND m.ID_DI_INGEST_MANIFEST_ORIGINAL IS NULL AND NOT EXISTS",
  "  (SELECT 1 FROM BDQ.DQ_PROFILE_COLUMN p WHERE p.ID_DI_INGEST_RUN = m.ID_DI_INGEST_RUN",
  "  AND p.ID_DI_INGEST_MANIFEST = m.ID_DI_INGEST_MANIFEST)) AS N_NO_PROFILE,",
  "(SELECT COUNT(*) FROM BDQ.DQ_PROFILE_COLUMN",
  "  WHERE PROFILE_KIND = 'TEXT' AND TOP_VALUES IS NULL AND QTD_NULL < ROW_COUNT)",
  "  AS N_TEXT_NO_TOP",
  "FROM DUAL"
))
print(checkCounts, row.names = FALSE)
backupZips <- list.files("/soft/bdq/backup/csv", recursive = TRUE)
inputZips <- list.files("/soft/bdq/data/Entrada/extratoresantigos")
message("ZIPs no backup: ", paste(backupZips, collapse = ", "))
stopifnot(
  checkCounts$N_RUN == 4,
  checkCounts$N_MANIFEST == 13,
  checkCounts$N_CONCLUDED == 12,
  checkCounts$N_STAGE == 0,
  checkCounts$N_OPEN == 0,
  checkCounts$N_CONTA_09 == 3,
  checkCounts$N_CONTA_10 == 1,
  checkCounts$N_CONTA_11 == 4,
  checkCounts$N_MOVIMENTO == 3700,
  checkCounts$N_CANAL == 5,
  checkCounts$N_NO_PROFILE == 0,
  checkCounts$N_TEXT_NO_TOP == 0,
  length(backupZips) == 6L,
  length(inputZips) == 0L
)

####
## Fim
#
