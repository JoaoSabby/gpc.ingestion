# Pacotes e funcoes do projeto
source("_Setup.R")

# Execucao mais recente entre as que registraram mais entregas
lastRun <- DuckdbOracleQuery(paste(
  "SELECT ID_DI_INGEST_RUN FROM BDQ.DI_INGEST_MANIFEST GROUP BY ID_DI_INGEST_RUN",
  "ORDER BY COUNT(*) DESC, ID_DI_INGEST_RUN DESC FETCH FIRST 1 ROW ONLY"
))$ID_DI_INGEST_RUN

# Entregas da execucao
runManifests <- DuckdbOracleQuery(paste0(
  "SELECT TABLE_CODE, TO_CHAR(DATA_REFERENCIA, 'YYYY-MM-DD') AS DATA_REFERENCIA, ",
  "INGEST_PHASE, LOADED_ROW_COUNT FROM BDQ.DI_INGEST_MANIFEST ",
  "WHERE ID_DI_INGEST_RUN = '", lastRun, "'"
))

# Resultado no formato devolvido pela IngestCurrent
ingestionResults <- tibble(
  TABLE_CODE = runManifests$TABLE_CODE,
  DATA_REFERENCIA = runManifests$DATA_REFERENCIA,
  LOAD_STATUS = fifelse(runManifests$INGEST_PHASE == "CONCLUDED", "COMPLETE", "FAIL"),
  LOADED_ROW_COUNT = as.integer64(runManifests$LOADED_ROW_COUNT),
  MESSAGE = "",
  ID_DI_INGEST_RUN = lastRun
)

# Grava a configuracao do projeto, lida pelo painel
ConfigPipeline()

print(CreateIngestionDashboard(ingestionResults = ingestionResults))
