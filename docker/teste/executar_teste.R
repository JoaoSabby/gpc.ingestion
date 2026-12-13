
# Pacotes e funcoes do projeto
source("/soft/bdq/link/ufrgs/gpc.ingestion/_Setup.R")

# Funcoes auxiliares do roteiro de teste
source("docker/teste/RunExpectedError.R")
source("docker/teste/ShowOracle.R")
source("docker/teste/WriteTestZip.R")

message("\n#### 1. IngestCurrent: mes 2026-09, quatro tabelas")
resultSeptember <- IngestCurrent()
print(resultSeptember)
stopifnot(all(resultSeptember$LOAD_STATUS == "COMPLETE"), nrow(resultSeptember) == 4L)

message("\n#### 2. IngestCurrent: mes 2026-10, TST_CONTA com coluna nova reprova a carga")
columnError <- RunExpectedError("IngestCurrent com coluna nova", IngestCurrent())
stopifnot(grepl("tstv01: .*coluna fora da tabela de destino", conditionMessage(columnError)))
stopifnot(length(list.files("/soft/bdq/data/Entrada/extratoresantigos")) == 4L)

message("\n#### 3. ZIP corrigido sem a coluna nova; so a TST_CONTA e processada")
WriteTestZip(
  zipPath  = "/soft/bdq/data/Entrada/extratoresantigos/bdqv01_20261001.zip",
  zipFiles = list(
    tstv01_20261001.txt = c("abc;A;11;2025-01-15", "2;Z;21;", "3;A;5;2025-01-01"),
    tstv01_20261001_layout.txt = c("CAMPO;TIPO", "SEQUENCIA_CLIENTE;N", "COD_SITUACAO;C",
      "VALOR;N", "DATA_ABERTURA;D"),
    tstv03_20261001.txt = c("1;1.5;2026-01-01 10:00:00.123;2026-01-01;abcd;ok",
      "2;1.12345678901;;;;", "3;2;2026-01-01 10:00:00.1234;;;",
      "4;2;2026-01-01 10:00:00.123456789;;;", "5;2;;10000-01-01;;", "6;2;;;ééééé;",
      "7;2;;;;éééééééé", "16777216;3;;;;", "9;infinity;;;;",
      "10;2;;2026-01-01 10:00:00.5;;", "11;123456789012345678.1234567891;;;;", "12;7;;;;"),
    tstv03_20261001_layout.txt = c("CAMPO", "CHAVE_BF", "VALOR_N", "INSTANTE", "DATA_D",
      "TEXTO", "TEXTO2")
  )
)
resultOctober <- IngestCurrent()
print(resultOctober)
stopifnot(
  resultOctober$LOAD_STATUS[resultOctober$TABLE_CODE == "tstv01"] == "COMPLETE",
  all(resultOctober$LOAD_STATUS[resultOctober$TABLE_CODE != "tstv01"] == "SKIPPED")
)

message("\n#### 4. IngestCurrent: mes 2026-11, quatro tabelas")
resultNovember <- IngestCurrent()
print(resultNovember)
stopifnot(all(resultNovember$LOAD_STATUS == "COMPLETE"), nrow(resultNovember) == 4L)

message("\n#### 5. IngestCurrent sem ZIP na entrada")
stopifnot(isFALSE(IngestCurrent()))

message("\n#### 6. Conferencia no Oracle")
ShowOracle("DI_INGEST_RUN", paste(
  "SELECT ID_DI_INGEST_RUN, SOURCE_KIND, RUN_REASON FROM BDQ.DI_INGEST_RUN",
  "ORDER BY ID_DI_INGEST_RUN"
))
ShowOracle("DI_INGEST_MANIFEST", paste(
  "SELECT SUBSTR(ID_DI_INGEST_RUN, 1, 13) AS EXECUCAO, TABLE_CODE,",
  "TO_CHAR(DATA_REFERENCIA, 'YYYY-MM') AS MES, SUBSTR(ZIP_SHA256, 1, 12) AS ZIP_SHA256,",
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
ShowOracle("Linhas nas tabelas UPSERT", paste(
  "SELECT 'TST_CANAL' AS TABELA, COUNT(*) AS LINHAS FROM BDQ.TST_CANAL UNION ALL",
  "SELECT 'TST_BORDA', COUNT(*) FROM BDQ.TST_BORDA"
))
ShowOracle("Auditoria por execucao, tabela e tipo", paste(
  "SELECT SUBSTR(ID_DI_INGEST_RUN, 1, 13) AS EXECUCAO, TABLE_CODE,",
  "TO_CHAR(DATA_REFERENCIA, 'YYYY-MM') AS MES, CONSTRAINT_TYPE, COUNT(*) AS N",
  "FROM BDQ.DI_INGEST_AUDIT GROUP BY ID_DI_INGEST_RUN, TABLE_CODE, DATA_REFERENCIA,",
  "CONSTRAINT_TYPE ORDER BY 1, 2, 4"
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
  "(SELECT COUNT(*) FROM BDQ.DI_INGEST_AUDIT WHERE CONSTRAINT_TYPE = 'EXTRA_COLUMN')",
  "  AS N_EXTRA_COLUMN,",
  "(SELECT COUNT(*) FROM USER_TABLES WHERE TABLE_NAME LIKE '%\\_STAGE' ESCAPE '\\') AS N_STAGE,",
  "(SELECT COUNT(*) FROM USER_TAB_PARTITIONS WHERE TABLE_NAME LIKE 'TST_%'",
  "  AND PARTITION_NAME NOT LIKE '%LEGACY' AND READ_ONLY <> 'YES') AS N_OPEN,",
  "(SELECT COUNT(*) FROM BDQ.TST_CONTA WHERE DATA_REFERENCIA = DATE '2026-09-01') AS N_CONTA_09,",
  "(SELECT COUNT(*) FROM BDQ.TST_CONTA WHERE DATA_REFERENCIA = DATE '2026-10-01') AS N_CONTA_10,",
  "(SELECT COUNT(*) FROM BDQ.TST_CONTA WHERE DATA_REFERENCIA = DATE '2026-11-01') AS N_CONTA_11,",
  "(SELECT COUNT(*) FROM BDQ.TST_MOVIMENTO) AS N_MOVIMENTO,",
  "(SELECT COUNT(*) FROM BDQ.TST_CANAL) AS N_CANAL,",
  "(SELECT COUNT(*) FROM BDQ.DI_INGEST_MANIFEST m WHERE NOT EXISTS",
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
  checkCounts$N_MANIFEST == 12,
  checkCounts$N_EXTRA_COLUMN == 1,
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
message("\nTESTE CONCLUIDO: todas as verificacoes passaram.")
####
## Fim
#
