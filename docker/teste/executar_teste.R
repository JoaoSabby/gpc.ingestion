
# Pacotes e funcoes do projeto
source("_Setup.R")

# Funcoes auxiliares do roteiro de teste
source("docker/teste/RunExpectedError.R")
source("docker/teste/ShowOracle.R")

message("\n#### 1. IngestCurrent: mes 2026-09, tres tabelas em paralelo")
IngestCurrent()

message("\n#### 2. IngestCurrent: mes 2026-10")
IngestCurrent()

message("\n#### 3. IngestCurrent sem ZIP na entrada")
RunExpectedError("IngestCurrent sem ZIP", IngestCurrent())

message("\n#### 4. IngestBackup de rotina: meses ja carregados sao pulados")
backupSkipped <- IngestBackup(tableName = "TST_CONTA")
stopifnot(all(backupSkipped$LOAD_STATUS == "SKIPPED"), nrow(backupSkipped) == 2L)

message("\n#### 5. IngestBackup justificado: recarga do mes 2026-09 da TST_CONTA")
backupReload <- IngestBackup(
  tableName = "TST_CONTA",
  dataReferencia = as.Date("2026-09-01"),
  eventReason = "SOURCE_CORRECTED",
  reasonText = "Teste de recarga justificada"
)
stopifnot(all(backupReload$LOAD_STATUS == "COMPLETE"))

message("\n#### 6. Recarga sem justificativa e recusada")
RunExpectedError(
  "IngestBackup sem reasonText",
  IngestBackup(
    tableName = "TST_CONTA",
    dataReferencia = as.Date("2026-09-01"),
    eventReason = "LOAD_DEFECT"
  )
)

message("\n#### 7. UPSERT com menos linhas que o ultimo manifesto e recusado")
RunExpectedError(
  "IngestBackup UPSERT com perda de linhas",
  IngestBackup(
    tableName = "TST_BORDA",
    dataReferencia = as.Date("2026-09-01"),
    eventReason = "LOAD_DEFECT",
    reasonText = "Teste da regra do lote UPSERT"
  )
)

message("\n#### 8. Conferencia no Oracle")
ShowOracle("DI_LOAD_EVENT", paste(
  "SELECT TABLE_CODE, TO_CHAR(DATA_REFERENCIA, 'YYYY-MM') AS MES, LOAD_MODE, SOURCE_KIND,",
  "EVENT_REASON, SUBSTR(ID_DI_LOAD_EVENT, 1, 13) AS EVENTO FROM BDQ.DI_LOAD_EVENT",
  "ORDER BY CREATED_AT"
))
ShowOracle("DI_LOAD_MANIFEST", paste(
  "SELECT TABLE_CODE, TO_CHAR(DATA_REFERENCIA, 'YYYY-MM') AS MES, FILE_ENCODING,",
  "TOTAL_ROW_COUNT AS LIDAS, VALID_ROW_COUNT AS VALIDAS, REJECTED_ROW_COUNT AS REJEITADAS,",
  "LOADED_ROW_COUNT AS CARREGADAS, PARTITION_NAME FROM BDQ.DI_LOAD_MANIFEST ORDER BY CREATED_AT"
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
ShowOracle("Auditoria por evento e tipo", paste(
  "SELECT e.TABLE_CODE, TO_CHAR(e.DATA_REFERENCIA, 'YYYY-MM') AS MES, a.CONSTRAINT_TYPE,",
  "a.SEVERITY, COUNT(*) AS N FROM BDQ.DI_LOAD_AUDIT a JOIN BDQ.DI_LOAD_EVENT e",
  "ON e.ID_DI_LOAD_EVENT = a.ID_DI_LOAD_EVENT GROUP BY e.TABLE_CODE, e.DATA_REFERENCIA,",
  "a.CONSTRAINT_TYPE, a.SEVERITY ORDER BY 1, 2, 3"
))
ShowOracle("Perfil por manifesto", paste(
  "SELECT m.TABLE_CODE, TO_CHAR(m.DATA_REFERENCIA, 'YYYY-MM') AS MES, COUNT(*) AS COLUNAS,",
  "MAX(p.ROW_COUNT) AS LINHAS FROM BDQ.DI_LOAD_PROFILE p JOIN BDQ.DI_LOAD_MANIFEST m",
  "ON m.ID_DI_LOAD_MANIFEST = p.ID_DI_LOAD_MANIFEST GROUP BY m.TABLE_CODE, m.DATA_REFERENCIA,",
  "m.CREATED_AT ORDER BY m.CREATED_AT"
))
ShowOracle("Perfil da TST_CONTA 2026-09 (ultima carga)", paste(
  "SELECT COLUMN_NAME, PROFILE_KIND, IS_ENUM, ROW_COUNT, QTD_NULL, QTD_DISTINCT, MIN_VALUE,",
  "MAX_VALUE, QTD_ZEROS, Q01_VALUE, Q50_VALUE, Q99_VALUE, SKEWNESS_VALUE, KURTOSIS_VALUE,",
  "TUKEY_LOWER_FENCE, TUKEY_UPPER_FENCE, QTD_EMPTY, MAX_LENGTH, MODE_VALUE, MODE_COUNT, ENTROPY",
  "FROM BDQ.DI_LOAD_PROFILE WHERE TABLE_NAME = 'TST_CONTA'",
  "AND DATA_REFERENCIA = DATE '2026-09-01' ORDER BY COLUMN_NAME"
))
ShowOracle("Valores em JSON das colunas de texto da TST_CONTA 2026-09", paste(
  "SELECT COLUMN_NAME, TOP_VALUES, CATEGORY_VALUES FROM BDQ.DI_LOAD_PROFILE",
  "WHERE TABLE_NAME = 'TST_CONTA' AND DATA_REFERENCIA = DATE '2026-09-01'",
  "AND PROFILE_KIND = 'TEXT' ORDER BY COLUMN_NAME"
))

# Verificacoes automaticas do roteiro
checkCounts <- DuckdbOracleQuery(paste(
  "SELECT",
  "(SELECT COUNT(*) FROM BDQ.DI_LOAD_EVENT) AS N_EVENT,",
  "(SELECT COUNT(*) FROM BDQ.DI_LOAD_MANIFEST) AS N_MANIFEST,",
  "(SELECT COUNT(*) FROM USER_TABLES WHERE TABLE_NAME LIKE '%\\_LOAD' ESCAPE '\\') AS N_LOAD,",
  "(SELECT COUNT(*) FROM USER_TAB_PARTITIONS WHERE TABLE_NAME LIKE 'TST_%'",
  "  AND PARTITION_NAME NOT LIKE '%LEGACY' AND READ_ONLY <> 'YES') AS N_OPEN,",
  "(SELECT COUNT(*) FROM BDQ.TST_CONTA WHERE DATA_REFERENCIA = DATE '2026-09-01') AS N_CONTA_09,",
  "(SELECT COUNT(*) FROM BDQ.TST_CANAL) AS N_CANAL,",
  "(SELECT COUNT(*) FROM BDQ.DI_LOAD_MANIFEST m WHERE NOT EXISTS",
  "  (SELECT 1 FROM BDQ.DI_LOAD_PROFILE p",
  "  WHERE p.ID_DI_LOAD_MANIFEST = m.ID_DI_LOAD_MANIFEST) AND NOT EXISTS",
  "  (SELECT 1 FROM BDQ.DI_LOAD_MANIFEST n WHERE n.TABLE_CODE = m.TABLE_CODE",
  "  AND n.DATA_REFERENCIA = m.DATA_REFERENCIA AND n.CREATED_AT > m.CREATED_AT)) AS N_NO_PROFILE,",
  "(SELECT COUNT(*) FROM BDQ.DI_LOAD_PROFILE p JOIN BDQ.DI_LOAD_MANIFEST m",
  "  ON m.ID_DI_LOAD_MANIFEST = p.ID_DI_LOAD_MANIFEST WHERE EXISTS",
  "  (SELECT 1 FROM BDQ.DI_LOAD_MANIFEST n WHERE n.TABLE_CODE = m.TABLE_CODE",
  "  AND n.DATA_REFERENCIA = m.DATA_REFERENCIA AND n.CREATED_AT > m.CREATED_AT))",
  "  AS N_STALE_PROFILE,",
  "(SELECT COUNT(*) FROM BDQ.DI_LOAD_PROFILE",
  "  WHERE PROFILE_KIND = 'TEXT' AND TOP_VALUES IS NULL AND QTD_NULL < ROW_COUNT)",
  "  AS N_TEXT_NO_TOP",
  "FROM DUAL"
))
print(checkCounts, row.names = FALSE)
backupZips <- list.files("/soft/bdq/backup/csv", recursive = TRUE)
inputZips <- list.files("/soft/bdq/data/Entrada/extratoresantigos")
message("ZIPs no backup: ", paste(backupZips, collapse = ", "))
stopifnot(
  checkCounts$N_EVENT == 8,
  checkCounts$N_MANIFEST == 7,
  checkCounts$N_LOAD == 0,
  checkCounts$N_OPEN == 0,
  checkCounts$N_CONTA_09 == 3,
  checkCounts$N_CANAL == 4,
  checkCounts$N_NO_PROFILE == 0,
  checkCounts$N_STALE_PROFILE == 0,
  checkCounts$N_TEXT_NO_TOP == 0,
  length(backupZips) == 4L,
  length(inputZips) == 0L
)
message("\nTESTE CONCLUIDO: todas as verificacoes passaram.")
####
## Fim
#
