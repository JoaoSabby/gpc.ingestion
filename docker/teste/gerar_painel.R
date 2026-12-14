#' @title Geração do painel de ingestão no teste
#'
#' @description
#' Gera, no ambiente de teste, o painel HTML com o resultado da execução mais recente
#' entre as que carregaram mais tabelas.
#'
#' @details
#' Grava a configuração do projeto, lida pelo painel, e chama a
#' `CreateIngestionDashboard()`. O painel está fora da `IngestCurrent()` por enquanto.
#'
#' @references
#' Nenhuma referência verificável identificada.
#'
#' @md
#'
#' @author
#' {{< include /authors/authors.qmd >}}

# Pacotes e funcoes do projeto
source("_Setup.R")

# Painel com o resultado da execucao mais recente entre as que carregaram mais tabelas
lastRun <- DuckdbOracleQuery(paste(
  "SELECT TASK_RUN_ID FROM BDQ.DI_LOAD_EVENT GROUP BY TASK_RUN_ID",
  "ORDER BY COUNT(*) DESC, MAX(CREATED_AT) DESC FETCH FIRST 1 ROW ONLY"
))$TASK_RUN_ID
runEvents <- DuckdbOracleQuery(paste0(
  "SELECT e.TABLE_CODE, TO_CHAR(e.DATA_REFERENCIA, 'YYYY-MM-DD') AS DATA_REFERENCIA, ",
  "e.ID_DI_LOAD_EVENT, m.LOADED_ROW_COUNT FROM BDQ.DI_LOAD_EVENT e LEFT JOIN BDQ.DI_LOAD_MANIFEST m ",
  "ON m.ID_DI_LOAD_EVENT = e.ID_DI_LOAD_EVENT WHERE e.TASK_RUN_ID = '", lastRun, "'"
))
ingestionResults <- tibble(
  TABLE_CODE = runEvents$TABLE_CODE,
  DATA_REFERENCIA = runEvents$DATA_REFERENCIA,
  ID_DI_LOAD_EVENT = runEvents$ID_DI_LOAD_EVENT,
  LOAD_STATUS = fifelse(is.na(runEvents$LOADED_ROW_COUNT), "FAIL", "COMPLETE"),
  LOADED_ROW_COUNT = runEvents$LOADED_ROW_COUNT,
  MESSAGE = "",
  EVENT_RUN_ID = lastRun
)
# Grava a configuracao do projeto, lida pelo painel
ConfigPipeline()

print(CreateIngestionDashboard(ingestionResults = ingestionResults))
