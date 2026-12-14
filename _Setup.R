#' @title Carga dos pacotes e das funções do projeto
#'
#' @description
#' Carrega os pacotes do projeto sem instalar nem atualizar, resolve os nomes repetidos
#' entre pacotes e carrega as funções corporativas, as funções gerais novas e as funções
#' do projeto.
#'
#' @details
#' 1. Carrega os pacotes com `p_load(install = FALSE, update = FALSE)`.
#' 1. Executa o `ResolveFunctionNameConflict.R` do `gpc.gerais`, que fixa com o
#'     `conflicted` a função preferida de cada nome repetido.
#' 1. Carrega por `tar_source()` as funções de `R_DIR_GERAIS` (padrão
#'     `/soft/bdq/link/ufrgs/gpc.gerais/Funcoes`), de `gpc.gerais/Funcoes` e de `Funcoes`.
#'
#' É chamado pelo `_Main.R` e pelo `_targets.R`, este com o caminho completo.
#'
#' @references
#' pacman: Package Management Tool. https://cran.r-project.org/package=pacman
#'
#' conflicted: An Alternative Conflict Resolution Strategy. https://conflicted.r-lib.org/
#'
#' @md
#'
#' @author
#' {{< include /authors/authors.qmd >}}

# Carrega os pacotes sem instalar nem atualizar
p_load(
  conflicted,
  rlang, cli, glue, crayon, magrittr,
  digest, zip, yaml, jsonlite, bit64,
  stringi, stringr,
  htmltools, bslib, reactable, echarts4r, httpuv, callr, processx,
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

# Funcoes corporativas, funcoes gerais novas e funcoes do ingestion
tar_source(c(
  Sys.getenv("R_DIR_GERAIS", "/soft/bdq/link/ufrgs/gpc.gerais/Funcoes"),
  "gpc.gerais/Funcoes",
  "Funcoes"
))

####
## Fim
#
