# Carrega os pacotes sem instalar nem atualizar
p_load(
  conflicted,
  rlang, cli, glue, crayon, magrittr,
  digest, zip, yaml, jsonlite, bit64,
  stringi, stringr,
  htmltools, bslib, reactable, echarts4r, httpuv, callr,
  data.table, collapse,
  tibble, purrr, tidyr, dplyr, lubridate,
  DBI, ROracle, dbplyr, blob,
  duckdb, duckplyr, arrow,
  snakecase, redux,
  logger, autometric,
  mirai, crew, targets, tarchetypes,
  install = FALSE,
  update = FALSE
)

# Resolve os nomes repetidos entre os pacotes carregados
source("/soft/bdq/link/ufrgs/gpc.gerais/Sources/ResolveFunctionNameConflict.R")

# Driver padrao do Db para leitura do Oracle: DuckDB com a extensao oraduck
options(oracle_r = "duckdb_oraduck")

# Funcoes corporativas, funcoes gerais novas e funcoes do ingestion
tar_source(c(
  Sys.getenv("R_DIR_GERAIS", "/soft/bdq/link/ufrgs/gpc.gerais/Funcoes"),
  "gpc.gerais/Funcoes",
  "Funcoes"
))

####
## Fim
#
