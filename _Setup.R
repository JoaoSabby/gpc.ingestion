
# Pacotes do pipeline, carregados tambem nos workers do targets pelo tar_option_set; a ordem
# faz o dplyr e o lubridate prevalecerem sobre o data.table nos workers, sem o conflicted
pipelinePackages <- c(
  "cli",
  "glue",
  "rlang",
  "tibble",
  "data.table",
  "collapse",
  "purrr",
  "magrittr",
  "tidyr",
  "dplyr",
  "dbplyr",
  "stringr",
  "lubridate",
  "DBI",
  "duckdb",
  "blob",
  "digest",
  "zip",
  "snakecase",
  "redux",
  "autometric",
  "targets",
  "tarchetypes",
  "crew"
)

# Pacotes so da task: conflitos de nomes, painel HTML e painel ao vivo
taskPackages <- c(
  "conflicted",
  "jsonlite",
  "htmltools",
  "bslib",
  "reactable",
  "echarts4r",
  "httpuv",
  "callr"
)

# Carrega os pacotes sem instalar; nos workers o zip, carregado depois do utils, ja prevalece
pacman::p_load(
  char = c(taskPackages, pipelinePackages),
  install = FALSE
)

# Resolve os nomes repetidos entre os pacotes carregados
conflicts_prefer(
  zip::unzip,
  zip::zip,
  dplyr::filter,
  dplyr::lag,
  dplyr::first,
  dplyr::last,
  dplyr::between,
  purrr::transpose,
  purrr::set_names,
  dplyr::sql,
  dplyr::ident,
  rlang::`:=`,
  lubridate::month,
  lubridate::year,
  lubridate::wday,
  lubridate::mday,
  lubridate::yday,
  lubridate::week,
  lubridate::isoweek,
  lubridate::quarter,
  lubridate::hour,
  lubridate::minute,
  lubridate::second,
  .quiet = TRUE
)

# Funcoes corporativas, funcoes gerais novas e funcoes do ingestion
tar_source(c(
  Sys.getenv("R_DIR_GERAIS", "/soft/bdq/link/ufrgs/gpc.gerais/Funcoes"),
  "gpc.gerais/Funcoes",
  "Funcoes"
))
####
## Fim
#
