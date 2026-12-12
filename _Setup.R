
# Pacotes do projeto; conflitos de nomes resolvidos pelo conflicted
library(conflicted)
library(cli)
library(rlang)
library(DBI)
library(duckdb)
library(glue)
library(digest)
library(zip)
library(yaml)
library(mirai)
library(autometric)
library(callr)
library(httpuv)
library(targets)
library(tarchetypes)
library(jsonlite)
library(htmltools)
library(bslib)
library(reactable)
library(echarts4r)
library(tibble)
library(dplyr)
library(dbplyr)
library(purrr)
library(stringr)
library(snakecase)
library(redux)
conflicts_prefer(zip::unzip, zip::zip, dplyr::filter, dplyr::lag, purrr::set_names, .quiet = TRUE)

# Funcoes corporativas, funcoes gerais novas e funcoes do ingestion
tar_source(c(
  Sys.getenv("R_DIR_GERAIS", "/soft/bdq/link/ufrgs/gpc.gerais/Funcoes"),
  "gpc.gerais/Funcoes",
  "Funcoes"
))
####
## Fim
#
